import SakinaKit

@MainActor
enum NotchActivities {
    static func start() {
        let music = MusicActivity()
        let contents: [any NotchActivityContent] = [
            PowerActivity(), HUDActivity(), AdhanActivity(), music, SongTitleActivity(), CompanionActivity(), DhikrActivity(),
            TaskAlertActivity(), FocusTimerActivity(), FocusFinishedActivity(),
            LinkCleanedActivity(), KeepAwakeActivity(), KeepAwakeEndedActivity(), AirDropSentActivity(),
            HeadphonesActivity(),
        ]
        contents.forEach(NotchSlotController.shared.register)
        music.start()
        Companion.shared.start()
        PlannerServices.shared.start()
        FocusController.shared.start()
        ClipboardController.shared.start()
        PowerAlerts.shared.start()
        KeepAwake.shared.start()
        HeadphoneMonitor.shared.start()
        LockScreenController.shared.start()
    }
}
