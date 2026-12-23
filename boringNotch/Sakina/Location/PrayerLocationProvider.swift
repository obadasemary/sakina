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
    @ObservationIgnored private var lastFix: CLLocation?
    @ObservationIgnored private var timeoutTask: Task<Void, Never>?
    @ObservationIgnored private var geocodeTask: Task<Void, Never>?
    @ObservationIgnored private var toggleTask: Task<Void, Never>?
    @ObservationIgnored private var timeZoneObserver: NSObjectProtocol?
    @ObservationIgnored private var isAutomatic = false
    @ObservationIgnored private let geocoder = CLGeocoder()

    private static let timeout: Duration = .seconds(15)
    private static let significantDistance: CLLocationDistance = 5000

    override private init() {
        super.init()
    }

    func start() {
        guard toggleTask == nil else { return }
        timeZoneObserver = NotificationCenter.default.addObserver(
            forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.timeZoneDidChange()
            }
        }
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

    private func restart() {
        stopUpdating()
        isAutomatic = Defaults[.useAutomaticLocation]
        if isAutomatic {
            needsManualCity = false
            if let stored = Defaults[.lastAutomaticLocation] ?? Defaults[.prayerLocation] {
                publish(stored)
            }
            beginUpdating()
        } else {
            Defaults[.lastAutomaticLocation] = nil
            useManualCity()
        }
    }

    private func timeZoneDidChange() {
        TimeZone.ReferenceType.resetSystemTimeZone()
        revision += 1
        restart()
    }

    private func beginUpdating() {
        let manager = self.manager ?? makeManager()
        scheduleTimeout()
        handle(manager.authorizationStatus)
    }

    private func makeManager() -> CLLocationManager {
        let manager = CLLocationManager()
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = Self.significantDistance
        manager.delegate = self
        self.manager = manager
        return manager
    }

    private func stopUpdating() {
        manager?.stopUpdatingLocation()
        timeoutTask?.cancel()
        geocodeTask?.cancel()
        geocoder.cancelGeocode()
        lastFix = nil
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
            timeoutTask?.cancel()
            Defaults[.lastAutomaticLocation] = nil
            useManualCity()
        case .notDetermined:
            manager?.requestWhenInUseAuthorization()
            manager?.startUpdatingLocation()
        default:
            manager?.startUpdatingLocation()
        }
    }

    private func useManualCity() {
        let city = Defaults[.prayerLocation]
        needsManualCity = isAutomatic || city == nil
        publish(city)
    }

    private func receive(_ fix: CLLocation) {
        guard isAutomatic, Defaults[.useAutomaticLocation] else { return }
        if let lastFix, fix.distance(from: lastFix) <= Self.significantDistance { return }
        lastFix = fix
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
            let location = Self.location(for: fix.coordinate, placemark: placemark)
            Defaults[.lastAutomaticLocation] = location
            self.publish(location)
            self.timeoutTask?.cancel()
        }
    }

    private func publish(_ newLocation: PrayerLocation?) {
        location = newLocation
        revision += 1
        if Defaults[.prayerSettings] == nil, let country = newLocation?.countryCode {
            Defaults[.prayerSettings] = PrayerSettings(preset: .forCountry(country))
        }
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
        guard (error as? CLError)?.code == .denied else { return }
        Task { @MainActor in
            self.handle(.denied)
        }
    }
}
