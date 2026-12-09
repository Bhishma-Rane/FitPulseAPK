//
//  FeedbackManager.swift
//  WorkoutTracker
//
//  Haptics (where available) plus short system sounds for rep/rest/click
//  feedback, both gated by the toggles in Settings / WorkoutStore.
//

import UIKit
import AudioToolbox

enum FeedbackManager {

    // Standard iOS system sound IDs — no bundled audio files required.
    private enum SystemSound: SystemSoundID {
        case tick = 1104        // light tick, used for +1 rep
        case timerTick = 1103   // slightly different tick, used for timer ticks
        case complete = 1025    // positive "ding", used for set/workout complete
        case rest = 1005        // soft tone, used when rest ends
    }

    static func repIncrement(soundEnabled: Bool, hapticsEnabled: Bool) {
        if hapticsEnabled {
            let gen = UIImpactFeedbackGenerator(style: .medium)
            gen.impactOccurred()
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(SystemSound.tick.rawValue)
        }
    }

    static func setComplete(soundEnabled: Bool, hapticsEnabled: Bool) {
        if hapticsEnabled {
            let gen = UINotificationFeedbackGenerator()
            gen.notificationOccurred(.success)
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(SystemSound.complete.rawValue)
        }
    }

    static func restFinished(soundEnabled: Bool, hapticsEnabled: Bool) {
        if hapticsEnabled {
            let gen = UIImpactFeedbackGenerator(style: .rigid)
            gen.impactOccurred()
        }
        if soundEnabled {
            AudioServicesPlaySystemSound(SystemSound.rest.rawValue)
        }
    }

    static func selectionTick(hapticsEnabled: Bool) {
        guard hapticsEnabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }
}
