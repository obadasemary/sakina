import Intents
import SakinaKit
import Security

enum MacFocusStatus {
    static let isAvailable: Bool = {
        guard let task = SecTaskCreateFromSelf(nil) else { return false }
        let entitlement = "com.apple.developer.usernotifications.communication" as CFString
        return SecTaskCopyValueForEntitlement(task, entitlement, nil) as? Bool == true
    }()

    static var current: MacFocus {
        let center = INFocusStatusCenter.default
        let isAllowed = isAvailable && center.authorizationStatus == .authorized
        return MacFocus(isAllowed: isAllowed, isFocused: isAllowed ? center.focusStatus.isFocused : nil)
    }

    static func askForPermission() async {
        guard isAvailable, INFocusStatusCenter.default.authorizationStatus == .notDetermined else { return }
        _ = await INFocusStatusCenter.default.requestAuthorization()
    }
}
