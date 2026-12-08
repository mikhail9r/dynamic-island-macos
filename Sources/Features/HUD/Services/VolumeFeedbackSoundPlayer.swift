internal import AppKit
import Foundation

final class VolumeFeedbackSoundPlayer {
    private let soundURL: URL?
    private var sound: NSSound?

    private static let feedbackDefaultsKey = "com.apple.sound.beep.feedback"
    private static let candidatePaths = [
        "/System/Library/LoginPlugins/BezelServices.loginPlugin/Contents/Resources/volume.aiff",
        "/System/Library/Components/CoreAudio.component/Contents/SharedSupport/SystemSounds/system/volume.aiff"
    ]

    init() {
        soundURL = Self.candidatePaths
            .map { URL(fileURLWithPath: $0) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    func playIfNeeded(shiftHeld: Bool) {
        guard shouldPlay(shiftHeld: shiftHeld) else { return }
        play()
    }

    private func shouldPlay(shiftHeld: Bool) -> Bool {
        let appFeedbackEnabled = UserDefaults.standard.object(forKey: "settings.hud.volumeFeedbackSound") as? Bool ?? true
        guard appFeedbackEnabled else { return false }

        let feedbackEnabled: Bool
        if UserDefaults.standard.object(forKey: Self.feedbackDefaultsKey) == nil {
            feedbackEnabled = true
        } else {
            feedbackEnabled = UserDefaults.standard.bool(forKey: Self.feedbackDefaultsKey)
        }

        return feedbackEnabled != shiftHeld
    }

    private func play() {
        guard let soundURL else { return }

        if sound == nil {
            sound = NSSound(contentsOf: soundURL, byReference: true)
        }

        guard let sound else { return }

        if sound.isPlaying {
            sound.stop()
        }
        sound.play()
    }
}
