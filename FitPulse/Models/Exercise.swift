//
//  Exercise.swift
//  WorkoutTracker
//
//  A single exercise definition: name, mode, sets, target, and info.
//

import Foundation

struct Exercise: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var name: String
    var mode: ExerciseMode
    var sets: Int
    /// Reps for .manualReps, seconds for .timedHold. Ignored for .freeTimer / .restDay.
    var target: Int
    var info: String

    var targetLabel: String {
        guard mode.usesTarget else { return "" }
        return "\(target) \(mode.targetUnit)"
    }

    var setsLabel: String {
        sets == 1 ? "1 set" : "\(sets) sets"
    }
}
