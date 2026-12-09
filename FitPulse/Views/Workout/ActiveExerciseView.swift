//
//  ActiveExerciseView.swift
//  WorkoutTracker
//
//  The active exercise screen. Tap anywhere to log a rep; a big play/pause
//  button starts/pauses a timed hold or free timer. A TimelineView keeps
//  the timer readout ticking without any manual Timer/Combine plumbing.
//

import SwiftUI

struct ActiveExerciseView: View {
    var viewModel: ActiveWorkoutViewModel
    var showInfo: () -> Void

    var body: some View {
        if let exercise = viewModel.currentExercise {
            ExerciseContent(viewModel: viewModel, exercise: exercise, showInfo: showInfo)
        } else {
            // Defensive fallback: should be unreachable since RoutineDetailView
            // only starts a workout for non-empty days, but this avoids any
            // possibility of an out-of-range crash if state ever gets out of sync.
            ContentUnavailableView("Nothing to show", systemImage: "exclamationmark.triangle",
                                    description: Text("This exercise couldn't be loaded."))
        }
    }
}

private struct ExerciseContent: View {
    var viewModel: ActiveWorkoutViewModel
    let exercise: Exercise
    var showInfo: () -> Void

    var body: some View {
        VStack(spacing: 28) {
            header

            Spacer()

            switch exercise.mode {
            case .manualReps:
                repsBody
            case .timedHold, .freeTimer:
                timerBody
            case .restDay:
                EmptyView() // never reached; routine view filters rest days out
            }

            Spacer()

            footer
        }
        .padding()
        .navigationTitle(exercise.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Info", systemImage: "info.circle", action: showInfo)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 6) {
            Text("Set \(viewModel.setIndex + 1) of \(exercise.sets)")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.secondary)
            LinearProgressBar(
                progress: Double(viewModel.setIndex) / Double(max(exercise.sets, 1)),
                tint: exercise.mode.tint
            )
            .frame(height: 6)
        }
    }

    // MARK: Manual reps

    private var repsBody: some View {
        Button {
            viewModel.incrementRep()
        } label: {
            VStack(spacing: 12) {
                ZStack {
                    ProgressRing(
                        progress: Double(viewModel.repsThisSet) / Double(max(exercise.target, 1)),
                        lineWidth: 18,
                        tint: exercise.mode.tint
                    )
                    .frame(width: 240, height: 240)

                    VStack(spacing: 4) {
                        Text("\(viewModel.repsThisSet)")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                        Text("of \(exercise.target) reps")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }
                Text("Tap anywhere to log a rep")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
    }

    // MARK: Timer modes

    private var timerBody: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let elapsed = viewModel.liveElapsedSeconds(at: context.date)
            let progress = exercise.mode == .timedHold
                ? Double(elapsed) / Double(max(exercise.target, 1))
                : 0

            VStack(spacing: 24) {
                ZStack {
                    if exercise.mode == .timedHold {
                        ProgressRing(progress: progress, lineWidth: 18, tint: exercise.mode.tint)
                            .frame(width: 240, height: 240)
                    }
                    VStack(spacing: 4) {
                        Text(timeString(elapsed))
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                            .monospacedDigit()
                        if exercise.mode == .timedHold {
                            Text("target \(exercise.target)s")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("free timer \u{2014} tap done when finished")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                HStack(spacing: 16) {
                    Button {
                        viewModel.toggleTimer()
                    } label: {
                        Label(viewModel.timerRunning ? "Pause" : "Start",
                              systemImage: viewModel.timerRunning ? "pause.fill" : "play.fill")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding()
                    }
                    .buttonStyle(.borderedProminent)

                    if exercise.mode == .freeTimer {
                        Button {
                            viewModel.finishFreeTimerManually()
                        } label: {
                            Label("Done", systemImage: "checkmark")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .padding()
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
            .onChange(of: context.date) { _, _ in
                viewModel.checkTimedHoldCompletion()
            }
        }
    }

    private var footer: some View {
        Text(exercise.info)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .lineLimit(2)
    }

    private func timeString(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
