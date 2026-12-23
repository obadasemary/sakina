import AppKit
import CoreLocation
import Defaults
import Foundation
import Observation
import SakinaKit

@MainActor
@Observable
final class PrayerLocationProvider: NSObject, CLLocationManagerDelegate {
    static let shared = PrayerLocationProvider()

    private(set) var location: PrayerLocation?
    private(set) var needsManualCity = false
    private(set) var revision = 0

    @ObservationIgnored private var manager: CLLocationManager?
    @ObservationIgnored private var lookup = LocationLookup()
    @ObservationIgnored private var retry = LocationRetry()
    @ObservationIgnored private var isRequestingFix = false
    @ObservationIgnored private var timeoutTask: Task<Void, Never>?
    @ObservationIgnored private var geocodeTask: Task<Void, Never>?
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var toggleTask: Task<Void, Never>?
    @ObservationIgnored private var isAutomatic = false
    @ObservationIgnored private let geocoder = CLGeocoder()

    private static let timeout: Duration = .seconds(15)

    override private init() {
        super.init()
    }

    func start() {
        guard toggleTask == nil else { return }
        observe(.NSSystemTimeZoneDidChange, in: .default) { $0.timeZoneDidChange() }
        observe(NSWorkspace.didWakeNotification, in: NSWorkspace.shared.notificationCenter) { $0.requestFix() }
        toggleTask = Task { [weak self] in
            for await automatic in Defaults.updates(.useAutomaticLocation, initial: false) {
                guard let self else { return }
                if automatic != self.isAutomatic {
                    self.restart()
                }
            }
        }
        restart()
    }

    func setManualCity(_ city: PrayerLocation) {
        Defaults[.prayerLocation] = city
        if !needsManualCity {
            Defaults[.useAutomaticLocation] = false
        }
        needsManualCity = Defaults[.useAutomaticLocation]
        publish(city)
    }

    private func observe(
        _ name: Notification.Name,
        in center: NotificationCenter,
        perform action: @escaping @Sendable @MainActor (PrayerLocationProvider) -> Void
    ) {
        center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                action(self)
            }
        }
    }

    private func restart() {
        isAutomatic = Defaults[.useAutomaticLocation]
        if isAutomatic {
            needsManualCity = false
            if let stored = Defaults[.lastAutomaticLocation] ?? Defaults[.prayerLocation] {
                publish(stored)
            }
            requestFix()
        } else {
            cancelRequest()
            forgetAutomaticLocation()
            useManualCity()
        }
    }

    private func timeZoneDidChange() {
        TimeZone.ReferenceType.resetSystemTimeZone()
        revision += 1
        requestFix()
    }

    private func requestFix() {
        retry.reset()
        attemptFix()
    }

    private func attemptFix() {
        guard isAutomatic else { return }
        cancelRequest()
        let manager = self.manager ?? makeManager()
        scheduleTimeout()
        handle(manager.authorizationStatus)
    }

    private func makeManager() -> CLLocationManager {
        let manager = CLLocationManager()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.delegate = self
        self.manager = manager
        return manager
    }

    private func cancelRequest() {
        manager?.stopUpdatingLocation()
        isRequestingFix = false
        timeoutTask?.cancel()
        retryTask?.cancel()
        geocodeTask?.cancel()
        geocoder.cancelGeocode()
    }

    private func scheduleRetry() {
        let delay = retry.nextDelay()
        retryTask?.cancel()
        retryTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.attemptFix()
        }
    }

    private func forgetAutomaticLocation() {
        Defaults[.lastAutomaticLocation] = nil
        lookup = LocationLookup()
    }

    private func scheduleTimeout() {
        timeoutTask = Task { [weak self] in
            try? await Task.sleep(for: Self.timeout)
            guard !Task.isCancelled, let self, Defaults[.lastAutomaticLocation] == nil else { return }
            self.useManualCity()
        }
    }

    private func handle(_ status: CLAuthorizationStatus) {
        guard isAutomatic else { return }
        switch status {
        case .denied, .restricted:
            cancelRequest()
            forgetAutomaticLocation()
            useManualCity()
        case .notDetermined:
            manager?.requestWhenInUseAuthorization()
        default:
            guard !isRequestingFix else { return }
            isRequestingFix = true
            manager?.requestLocation()
        }
    }

    private func useManualCity() {
        let city = Defaults[.prayerLocation]
        needsManualCity = isAutomatic || city == nil
        publish(city)
    }

    private func receive(_ fix: CLLocation) {
        isRequestingFix = false
        guard isAutomatic, Defaults[.useAutomaticLocation] else { return }
        guard lookup.isNeeded(for: Self.location(for: fix.coordinate, placemark: nil)) else { return }
        geocodeTask?.cancel()
        geocoder.cancelGeocode()
        geocodeTask = Task { [weak self] in
            guard let self else { return }
            let language = Locale(identifier: CityCatalog.language)
            let placemark = try? await self.geocoder
                .reverseGeocodeLocation(fix, preferredLocale: language)
                .first
            guard !Task.isCancelled, Defaults[.useAutomaticLocation] else { return }
            self.needsManualCity = false
            let location = self.lookup.resolve(
                Self.location(for: fix.coordinate, placemark: placemark),
                nameFound: placemark != nil,
                stored: Defaults[.lastAutomaticLocation]
            )
            Defaults[.lastAutomaticLocation] = location
            self.publish(location)
            self.timeoutTask?.cancel()
            if placemark == nil {
                self.scheduleRetry()
            }
        }
    }

    private func publish(_ newLocation: PrayerLocation?) {
        location = newLocation
        revision += 1
    }

    private static func location(
        for coordinate: CLLocationCoordinate2D,
        placemark: CLPlacemark?
    ) -> PrayerLocation {
        let nearestCity = CityCatalog.nearest(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            withinKilometers: 100
        )
        let timeZoneID = [placemark?.timeZone?.identifier, TimeZone.current.identifier]
            .compactMap { $0 }
            .first { TimeZone(identifier: $0) != nil } ?? TimeZone.gmt.identifier
        let name = placemark?.locality
            ?? placemark?.subAdministrativeArea
            ?? placemark?.administrativeArea
            ?? nearestCity?.localizedName
            ?? String(format: "%.2f, %.2f", coordinate.latitude, coordinate.longitude)
        return PrayerLocation(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            timeZoneID: timeZoneID,
            countryCode: placemark?.isoCountryCode ?? nearestCity?.country,
            displayName: name
        )
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.handle(status)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let fix = locations.last else { return }
        Task { @MainActor in
            self.receive(fix)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        let isDenied = (error as? CLError)?.code == .denied
        Task { @MainActor in
            guard self.isRequestingFix else { return }
            self.isRequestingFix = false
            if isDenied {
                self.handle(.denied)
            } else {
                self.scheduleRetry()
            }
        }
    }
}
