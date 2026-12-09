//
//  WorkoutSession.swift
//  WorkoutTracker
//
//  A completed workout, stored as structured, Codable history.
//

import Foundation

struct SetLogEntry: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var exerciseName: String
    var setNumber: Int
    var mode: ExerciseMode
    /// Reps completed, or seconds held/elapsed depending on mode.
    var result: Int

    var resultLabel: String {
        mode == .manualReps ? "\(result) reps" : "\(result)s"
    }
}

/// A view-friendly grouping of a session's set logs by exercise.
struct ExerciseGroup: Identifiable {
    var exerciseName: String
    var mode: ExerciseMode
    var sets: [SetLogEntry]

    var id: String { exerciseName }
}

struct WorkoutSession: Identifiable, Codable {
    var id: UUID = UUID()
    var date: Date
    var dayName: String
    var durationSeconds: Int
    var setLogs: [SetLogEntry]

    var exerciseCount: Int {
        Set(setLogs.map { $0.exerciseName }).count
    }

    var durationLabel: String {
        let m = durationSeconds / 60
        let s = durationSeconds % 60
        return "\(m)m \(s)s"
    }

    /// When the session started.
    var startDate: Date { date }

    /// When the session ended, derived from the start time + logged duration.
    var endDate: Date { date.addingTimeInterval(TimeInterval(durationSeconds)) }

    /// Set logs grouped by exercise, in the order each exercise was first performed.
    var setLogsByExercise: [ExerciseGroup] {
        var order: [String] = []
        var grouped: [String: [SetLogEntry]] = [:]
        for entry in setLogs {
            if grouped[entry.exerciseName] == nil {
                order.append(entry.exerciseName)
                grouped[entry.exerciseName] = []
            }
            grouped[entry.exerciseName]?.append(entry)
        }
        return order.map { name in
            ExerciseGroup(exerciseName: name, mode: grouped[name]?.first?.mode ?? .manualReps, sets: grouped[name] ?? [])
        }
    }

    /// Flattened CSV export: `date,day,exercise,set,mode,result` per set.
    static func csvHeader() -> String {
        "date,day,exercise,set,mode,result\n"
    }

    func csvRows() -> String {
        let df = ISO8601DateFormatter()
        let dateStr = df.string(from: date)
        return setLogs.map { entry in
            "\(dateStr),\(dayName),\(entry.exerciseName),\(entry.setNumber),\(entry.mode.rawValue),\(entry.resultLabel)\n"
        }.joined()
    }
}
