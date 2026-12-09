//
//  RestView.swift
//  WorkoutTracker
//
//  The rest countdown screen between sets. The countdown uses TimelineView
//  so it needs no manual timer bookkeeping.
//

import SwiftUI

struct RestView: View {
    var viewModel: ActiveWorkoutViewModel

    private var nextExercise: Exercise? {
        viewModel.exerciseIndex < viewModel.day.exercises.count
            ? viewModel.day.exercises[viewModel.exerciseIndex]
            : nil
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining = viewModel.restRemainingSeconds(at: context.date)
            let progress = Double(remaining) / Double(max(viewModel.restDurationSeconds, 1))

            VStack(spacing: 28) {
                Spacer()

                Text("Rest")
                    .font(.title.bold())
                    .foregroundStyle(.secondary)

                ZStack {
                    ProgressRing(progress: progress, lineWidth: 18, tint: .blue)
                        .frame(width: 220, height: 220)
                    Text("\(remaining)")
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText(countsDown: true))
                }

                if let nextExercise {
                    VStack(spacing: 4) {
                        Text("Up next")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(nextExercise.name)
                            .font(.title3.weight(.semibold))
                    }
                }

                Spacer()

                Button {
                    viewModel.skipRest()
                } label: {
                    Label("Skip Break", systemImage: "forward.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.bordered)
                .padding(.horizontal)
            }
            .padding()
            .onChange(of: context.date) { _, _ in
                viewModel.checkRestCompletion()
            }
        }
        .navigationBarBackButtonHidden()
    }
}
