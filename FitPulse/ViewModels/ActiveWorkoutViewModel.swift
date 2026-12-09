//
//  ActiveWorkoutViewModel.swift
//  WorkoutTracker
//
//  Drives an in-progress workout through exercise / rest / summary phases.
//  SwiftUI views call these methods directly from taps, and a TimelineView
//  redraws the timer-based UI every tick.
//

import Foundation
import Observation

enum WorkoutPhase {
    case exercise
    case rest
    case summary
}

@Observable
final class ActiveWorkoutViewModel {

    let day: DayPlan
    private let store: WorkoutStore

    private(set) var phase: WorkoutPhase = .exercise
    private(set) var exerciseIndex = 0
    private(set) var setIndex = 0

    // Manual rep counter
    private(set) var repsThisSet = 0

    // Timer-based modes (timedHold / freeTimer)
    private(set) var timerRunning = false
    private(set) var timerElapsedAtPause: TimeInterval = 0
    private var timerStartDate: Date?

    // Rest phase
    private(set) var restStartDate: Date = Date()
    var restDurationSeconds: Int { store.restDurationSeconds }

    // Session bookkeeping
    private var setLogs: [SetLogEntry] = []
    private let workoutStartDate = Date()

    var hapticsEnabled: Bool { store.hapticsEnabled }
    var soundEnabled: Bool { store.soundEnabled }

    init(day: DayPlan, store: WorkoutStore) {
        self.day = day
        self.store = store
    }

    var currentExercise: Exercise? { day.exercises[safe: exerciseIndex] }

    var isLastExercise: Bool { exerciseIndex == day.exercises.count - 1 }

    // MARK: - Live timer readout (called from a TimelineView, so it's cheap & pure)

    func liveElapsedSeconds(at now: Date = Date()) -> Int {
        var elapsed = timerElapsedAtPause
        if timerRunning, let start = timerStartDate {
            elapsed += now.timeIntervalSince(start)
        }
        return Int(elapsed)
    }

    func restRemainingSeconds(at now: Date = Date()) -> Int {
        let elapsed = Int(now.timeIntervalSince(restStartDate))
        return max(0, restDurationSeconds - elapsed)
    }

    // MARK: - Manual reps

    func incrementRep() {
        guard let ex = currentExercise, ex.mode == .manualReps else { return }
        repsThisSet += 1
        FeedbackManager.repIncrement(soundEnabled: soundEnabled, hapticsEnabled: hapticsEnabled)
        if repsThisSet >= ex.target {
            finishSet(result: repsThisSet)
        }
    }

    // MARK: - Timer modes

    func toggleTimer() {
        guard let ex = currentExercise, ex.mode == .timedHold || ex.mode == .freeTimer else { return }

        if timerRunning {
            if let start = timerStartDate {
                timerElapsedAtPause += Date().timeIntervalSince(start)
            }
            timerRunning = false
            timerStartDate = nil
        } else {
            timerStartDate = Date()
            timerRunning = true
        }
        FeedbackManager.selectionTick(hapticsEnabled: hapticsEnabled)
    }

    /// Call periodically (e.g. from a TimelineView) so a timed hold auto-completes
    /// once it reaches its target.
    func checkTimedHoldCompletion() {
        guard let ex = currentExercise, ex.mode == .timedHold, timerRunning else { return }
        if liveElapsedSeconds() >= ex.target {
            let final = liveElapsedSeconds()
            timerRunning = false
            timerStartDate = nil
            timerElapsedAtPause = 0
            finishSet(result: final)
        }
    }

    func finishFreeTimerManually() {
        guard let ex = currentExercise, ex.mode == .freeTimer else { return }
        let final = liveElapsedSeconds()
        timerRunning = false
        timerStartDate = nil
        finishSet(result: final)
    }

    // MARK: - Set / exercise progression

    private func finishSet(result: Int) {
        guard let ex = currentExercise else { return }
        setLogs.append(SetLogEntry(exerciseName: ex.name, setNumber: setIndex + 1, mode: ex.mode, result: result))
        FeedbackManager.setComplete(soundEnabled: soundEnabled, hapticsEnabled: hapticsEnabled)

        repsThisSet = 0
        timerElapsedAtPause = 0
        timerRunning = false
        timerStartDate = nil

        setIndex += 1
        if setIndex >= ex.sets {
            setIndex = 0
            exerciseIndex += 1
            if exerciseIndex >= day.exercises.count {
                finishWorkout()
                return
            }
        }

        restStartDate = Date()
        phase = .rest
    }

    func skipRest() {
        FeedbackManager.selectionTick(hapticsEnabled: hapticsEnabled)
        phase = .exercise
    }

    /// Call from a TimelineView tick; auto-advances once rest hits zero.
    func checkRestCompletion() {
        guard phase == .rest else { return }
        if restRemainingSeconds() <= 0 {
            FeedbackManager.restFinished(soundEnabled: soundEnabled, hapticsEnabled: hapticsEnabled)
            phase = .exercise
        }
    }

    private func finishWorkout() {
        phase = .summary
    }

    // MARK: - Summary

    var totalElapsedSeconds: Int {
        Int(Date().timeIntervalSince(workoutStartDate))
    }

    var completedSetLogs: [SetLogEntry] { setLogs }

    /// The session most recently persisted by `saveSession()`, so callers
    /// (e.g. the summary screen) can forward it to Apple Health.
    private(set) var savedSession: WorkoutSession?

    func saveSession() {
        let session = WorkoutSession(
            date: workoutStartDate,
            dayName: day.dayName,
            durationSeconds: totalElapsedSeconds,
            setLogs: setLogs
        )
        store.recordSession(session)
        savedSession = session
    }
}
