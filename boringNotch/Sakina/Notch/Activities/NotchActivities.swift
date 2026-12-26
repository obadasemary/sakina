import SakinaKit

@MainActor
enum NotchActivities {
    static func start() {
        let music = MusicActivity()
        let face = FaceActivity()
        let contents: [any NotchActivityContent] = [
            PowerActivity(), HUDActivity(), AdhanActivity(), music, SongTitleActivity(), face, DhikrActivity(),
            TaskAlertActivity(), FocusTimerActivity(), FocusFinishedActivity(),
            LinkCleanedActivity(), KeepAwakeActivity(), KeepAwakeEndedActivity(), AirDropSentActivity(),
        ]
        contents.forEach(NotchSlotController.shared.register)
        music.start()
        face.start()
        PlannerServices.shared.start()
        FocusController.shared.start()
        ClipboardController.shared.start()
        PowerAlerts.shared.start()
        KeepAwake.shared.start()
    }
}
