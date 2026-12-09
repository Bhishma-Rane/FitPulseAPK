//
//  ExerciseMode.swift
//  WorkoutTracker
//
//  The kind of exercise: manual rep counting, a timed hold, a free-running
//  timer, or a rest day.
//

import SwiftUI

enum ExerciseMode: String, Codable, CaseIterable, Identifiable {
    case manualReps
    case timedHold
    case freeTimer
    case restDay

    var id: String { rawValue }

    var label: String {
        switch self {
        case .manualReps: "Manual Reps"
        case .timedHold:  "Timed Hold"
        case .freeTimer:  "Free Timer"
        case .restDay:    "Rest Day"
        }
    }

    var shortLabel: String {
        switch self {
        case .manualReps: "Reps"
        case .timedHold:  "Hold"
        case .freeTimer:  "Timer"
        case .restDay:    "Rest"
        }
    }

    var systemImage: String {
        switch self {
        case .manualReps: "hand.tap.fill"
        case .timedHold:  "timer"
        case .freeTimer:  "stopwatch.fill"
        case .restDay:    "moon.zzz.fill"
        }
    }

    var tint: Color {
        switch self {
        case .manualReps: .orange
        case .timedHold:  .blue
        case .freeTimer:  .purple
        case .restDay:    .gray
        }
    }

    /// Whether a numeric "target" (reps or seconds) is meaningful for this mode.
    var usesTarget: Bool {
        self == .manualReps || self == .timedHold
    }

    var targetUnit: String {
        switch self {
        case .manualReps: "reps"
        case .timedHold, .freeTimer: "sec"
        case .restDay: ""
        }
    }
}
