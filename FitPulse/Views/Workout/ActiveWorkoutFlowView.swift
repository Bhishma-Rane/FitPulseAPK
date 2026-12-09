//
//  ActiveWorkoutFlowView.swift
//  WorkoutTracker
//
//  Full-screen container that owns the ActiveWorkoutViewModel for the
//  duration of a workout and swaps between the exercise / rest / summary
//  phases.
//

import SwiftUI

struct ActiveWorkoutFlowView: View {
    let day: DayPlan

    @Environment(\.dismiss) private var dismiss
    @Environment(WorkoutStore.self) private var store
    @State private var viewModel: ActiveWorkoutViewModel?
    @State private var showCancelConfirm = false
    @State private var infoExercise: Exercise?

    var body: some View {
        NavigationStack {
            Group {
                if let vm = viewModel {
                    switch vm.phase {
                    case .exercise:
                        ActiveExerciseView(viewModel: vm, showInfo: {
                            if let ex = vm.currentExercise { infoExercise = ex }
                        })
                    case .rest:
                        RestView(viewModel: vm)
                    case .summary:
                        WorkoutSummaryView(viewModel: vm, onDone: { dismiss() })
                    }
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if viewModel?.phase != .summary {
                        Button("Cancel", role: .destructive) { showCancelConfirm = true }
                    }
                }
            }
            .confirmationDialog("End this workout?", isPresented: $showCancelConfirm, titleVisibility: .visible) {
                Button("End Workout", role: .destructive) { dismiss() }
                Button("Keep Going", role: .cancel) {}
            }
            .sheet(item: $infoExercise) { ex in
                ExerciseInfoSheet(exercise: ex)
            }
        }
        .onAppear {
            if viewModel == nil {
                viewModel = ActiveWorkoutViewModel(day: day, store: store)
            }
        }
        .interactiveDismissDisabled()
    }
}
