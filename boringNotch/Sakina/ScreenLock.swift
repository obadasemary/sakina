import AppKit

@MainActor
final class ScreenLock {
    static let shared = ScreenLock()
    private static let settlingTime: Duration = .seconds(1)
    private static let recheckTime: Duration = .seconds(5)

    private(set) var isLocked: Bool
    private var handlers: [(Bool) -> Void] = []
    private var checkTask: Task<Void, Never>?

    private init() {
        isLocked = Self.sessionIsLocked
        let session = DistributedNotificationCenter.default()
        session.observe(Notification.Name("com.apple.screenIsLocked"), for: self) { $0.received(true) }
        session.observe(Notification.Name("com.apple.screenIsUnlocked"), for: self) { $0.received(false) }
        let workspace = NSWorkspace.shared.notificationCenter
        workspace.observe(NSWorkspace.didActivateApplicationNotification, for: self) { $0.checkSoon() }
        workspace.observe(NSWorkspace.sessionDidBecomeActiveNotification, for: self) { $0.checkSoon() }
        workspace.observe(NSWorkspace.screensDidWakeNotification, for: self) { $0.checkSoon() }
        checkDuringModals()
        checkSoon()
    }

    func onChange(_ handler: @escaping (Bool) -> Void) {
        handlers.append(handler)
    }

    func update(to locked: Bool) {
        guard locked != isLocked else { return }
        isLocked = locked
        handlers.forEach { $0(locked) }
    }

    private func received(_ locked: Bool) {
        update(to: locked)
        checkSoon()
    }

    private func checkSoon() {
        checkTask?.cancel()
        checkTask = Task { [weak self] in
            try? await Task.sleep(for: Self.settlingTime)
            guard !Task.isCancelled else { return }
            self?.update(to: Self.sessionIsLocked)
            repeat {
                try? await Task.sleep(for: Self.recheckTime)
                guard !Task.isCancelled else { return }
                self?.update(to: Self.sessionIsLocked)
            } while self?.isLocked == true
        }
    }

    private func checkDuringModals() {
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.update(to: Self.sessionIsLocked)
            }
        }
        RunLoop.main.add(timer, forMode: .modalPanel)
    }

    private static var sessionIsLocked: Bool {
        let session = CGSessionCopyCurrentDictionary() as? [String: Any]
        return session?["CGSSessionScreenIsLocked"] as? Bool ?? false
    }
}
