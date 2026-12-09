//
//  RoutineDetailView.swift
//  WorkoutTracker
//
//  A full scrollable list of a day's exercises.
//

import SwiftUI

struct RoutineDetailView: View {
    let day: DayPlan

    @Environment(WorkoutStore.self) private var store
    @State private var startWorkout = false
    @State private var infoExercise: Exercise?
    @State private var showEditor = false

    var body: some View {
        Group {
            if day.isRestDay {
                ContentUnavailableView(
                    "Rest Day",
                    systemImage: "moon.zzz.fill",
                    description: Text("Nothing scheduled for \(day.dayName). Add an exercise to get started.")
                )
            } else {
                List {
                    Section {
                        ForEach(day.exercises) { exercise in
                            ExerciseRow(exercise: exercise)
                                .contentShape(Rectangle())
                                .onTapGesture { infoExercise = exercise }
                        }
                    } footer: {
                        Text("Tap an exercise for instructions. Long-press \u{2192} Edit to change the plan.")
                    }
                }
            }
        }
        .navigationTitle(day.dayName)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit Plan", systemImage: "pencil") { showEditor = true }
            }
        }
        .safeAreaInset(edge: .bottom) {
            if !day.isRestDay {
                Button {
                    startWorkout = true
                } label: {
                    Label("Start Workout", systemImage: "play.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
                .padding()
            }
        }
        .sheet(item: $infoExercise) { ex in
            ExerciseInfoSheet(exercise: ex)
        }
        .sheet(isPresented: $showEditor) {
            NavigationStack {
                PlanEditorView(dayId: day.id)
            }
        }
        .fullScreenCover(isPresented: $startWorkout) {
            ActiveWorkoutFlowView(day: day)
        }
    }
}

private struct ExerciseRow: View {
    let exercise: Exercise

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: exercise.mode.systemImage)
                .font(.title3)
                .foregroundStyle(exercise.mode.tint)
                .frame(width: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(exercise.name).font(.headline)
                Text("\(exercise.setsLabel) \u{2022} \(exercise.targetLabel)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer()
            Image(systemName: "info.circle")
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
    }
}
