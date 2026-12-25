import AppKit

@MainActor
enum AlertSound {
    static func play() {
        NSSound(named: "Tink")?.play()
    }
}
