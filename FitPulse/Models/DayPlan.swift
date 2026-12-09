//
//  DayPlan.swift
//  WorkoutTracker
//
//  A single day's plan within the weekly workout schedule.
//

import Foundation

struct DayPlan: Identifiable, Codable {
    /// 0 = Sunday ... 6 = Saturday.
    var id: Int
    var dayName: String
    var exercises: [Exercise]

    static let weekdaySymbols = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    /// Safe accessor — never crashes even if `id` is somehow out of 0...6
    /// (e.g. corrupted/edited persisted JSON).
    static func weekdaySymbol(for id: Int) -> String {
        weekdaySymbols.indices.contains(id) ? weekdaySymbols[id] : "Day \(id)"
    }

    var isRestDay: Bool { exercises.isEmpty }

    var totalSets: Int { exercises.reduce(0) { $0 + $1.sets } }
}

extension Array {
    /// Bounds-checked subscript: returns nil instead of crashing on an
    /// out-of-range index.
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
