//
//  WorkoutStore.swift
//  FitPulse
//
//  Codable JSON persisted per-account in the app's Documents directory.
//  Single source of truth for the week plan and completed-session history.
//  All file paths and UserDefaults keys are keyed by UID.
//

import Foundation
import Observation
import SwiftUI

@Observable
final class WorkoutStore {

    private(set) var week: [DayPlan]
    private(set) var history: [WorkoutSession]

    /// Callback fired whenever a workout session is recorded (used for awarding XP).
    var onWorkoutRecorded: ((WorkoutSession) -> Void)?

    // User-editable workout settings — stored per-UID in UserDefaults.
    var restDurationSeconds: Int {
        didSet { save(restDurationSeconds, forKey: Keys.rest) }
    }
    var hapticsEnabled: Bool {
        didSet { save(hapticsEnabled, forKey: Keys.haptics) }
    }
    var soundEnabled: Bool {
        didSet { save(soundEnabled, forKey: Keys.sound) }
    }

    private var uid: String?
    private var planURL: URL?
    private var historyURL: URL?

    private enum Keys {
        static let rest    = "restDuration"
        static let haptics = "haptics"
        static let sound   = "sound"
    }

    init() {
        week = []
        history = []
        restDurationSeconds = 60
        hapticsEnabled = true
        soundEnabled = true
    }

    // MARK: - Account switching

    func switchAccount(to newUID: String) {
        uid = newUID
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        planURL    = docs.appendingPathComponent("workoutPlan-\(newUID).json")
        historyURL = docs.appendingPathComponent("workoutHistory-\(newUID).json")

        let defaults = UserDefaults.standard
        restDurationSeconds = defaults.object(forKey: prefKey(Keys.rest)) as? Int ?? 60
        hapticsEnabled = defaults.object(forKey: prefKey(Keys.haptics)) as? Bool ?? true
        soundEnabled = defaults.object(forKey: prefKey(Keys.sound)) as? Bool ?? true

        if let url = planURL, let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([DayPlan].self, from: data) {
            week = decoded
        } else {
            week = DefaultWorkoutData.seedWeek()
        }

        if let url = historyURL, let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([WorkoutSession].self, from: data) {
            history = decoded
        } else {
            history = []
        }
    }

    func reset() {
        uid = nil
        planURL = nil
        historyURL = nil
        week = DefaultWorkoutData.seedWeek()
        history = []
        restDurationSeconds = 60
        hapticsEnabled = true
        soundEnabled = true
    }

    // MARK: - Plan editing

    func updateDay(_ day: DayPlan) {
        guard let idx = week.firstIndex(where: { $0.id == day.id }) else { return }
        week[idx] = day
        savePlan()
    }

    func addExercise(_ exercise: Exercise, toDay dayId: Int) {
        guard let idx = week.firstIndex(where: { $0.id == dayId }) else { return }
        week[idx].exercises.append(exercise)
        savePlan()
    }

    func updateExercise(_ exercise: Exercise, inDay dayId: Int) {
        guard let dayIdx = week.firstIndex(where: { $0.id == dayId }),
              let exIdx = week[dayIdx].exercises.firstIndex(where: { $0.id == exercise.id }) else { return }
        week[dayIdx].exercises[exIdx] = exercise
        savePlan()
    }

    func deleteExercise(_ exercise: Exercise, fromDay dayId: Int) {
        guard let dayIdx = week.firstIndex(where: { $0.id == dayId }) else { return }
        week[dayIdx].exercises.removeAll { $0.id == exercise.id }
        savePlan()
    }

    func moveExercise(inDay dayId: Int, from offsets: IndexSet, to destination: Int) {
        guard let dayIdx = week.firstIndex(where: { $0.id == dayId }) else { return }
        week[dayIdx].exercises.move(fromOffsets: offsets, toOffset: destination)
        savePlan()
    }

    func resetToDefaults() {
        week = DefaultWorkoutData.seedWeek()
        savePlan()
    }

    /// Replaces the entire week's plan — used by AI Coach and cloud restore.
    func replaceWeek(_ newWeek: [DayPlan]) {
        week = newWeek
        savePlan()
    }

    private func savePlan() {
        guard let url = planURL,
              let data = try? JSONEncoder().encode(week) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - History

    func recordSession(_ session: WorkoutSession) {
        history.insert(session, at: 0)
        saveHistory()
        onWorkoutRecorded?(session)
    }

    func deleteSession(_ session: WorkoutSession) {
        history.removeAll { $0.id == session.id }
        saveHistory()
    }

    func clearHistory() {
        history.removeAll()
        saveHistory()
    }

    /// Replaces the entire history — used when restoring from cloud sync.
    func replaceHistory(_ newHistory: [WorkoutSession]) {
        history = newHistory
        saveHistory()
    }

    private func saveHistory() {
        guard let url = historyURL,
              let data = try? JSONEncoder().encode(history) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: - Export

    func historyCSV() -> String {
        var csv = WorkoutSession.csvHeader()
        for session in history.sorted(by: { $0.date < $1.date }) {
            csv += session.csvRows()
        }
        return csv
    }

    // MARK: - Stats

    /// Current consecutive-day streak, counting today backwards.
    var currentStreak: Int {
        let cal = Calendar.current
        let days = Set(history.map { cal.startOfDay(for: $0.date) })
        var streak = 0
        var cursor = cal.startOfDay(for: Date())
        while days.contains(cursor) {
            streak += 1
            guard let prev = cal.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }

    // MARK: - Helpers

    private func prefKey(_ base: String) -> String {
        guard let uid else { return base }
        return "\(base)-\(uid)"
    }

    private func save<T>(_ value: T, forKey base: String) {
        UserDefaults.standard.set(value, forKey: prefKey(base))
    }
}
