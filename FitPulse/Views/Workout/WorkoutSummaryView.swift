//
//  WorkoutSummaryView.swift
//  WorkoutTracker
//
//  Saves the completed session to WorkoutStore (and Apple Health, if
//  connected) and shows a recap of every set.
//

import SwiftUI

struct WorkoutSummaryView: View {
    var viewModel: ActiveWorkoutViewModel
    var onDone: () -> Void

    @Environment(HealthKitManager.self) private var healthKit
    @State private var saved = false

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                VStack(spacing: 8) {
                    Image(systemName: "checkmark.seal.fill")
                        .font(.system(size: 56))
                        .foregroundStyle(.green)
                    Text("Workout Complete!")
                        .font(.largeTitle.bold())
                    Text(timeString(viewModel.totalElapsedSeconds))
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 24)

                VStack(alignment: .leading, spacing: 10) {
                    SectionHeader(title: "Sets Logged")
                    ForEach(viewModel.completedSetLogs) { entry in
                        HStack {
                            Text(entry.exerciseName).font(.subheadline.weight(.medium))
                            Spacer()
                            Text("Set \(entry.setNumber)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Text(entry.resultLabel)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                        .padding(.vertical, 6)
                        Divider()
                    }
                }
                .cardStyle()

                Button {
                    onDone()
                } label: {
                    Label("Done", systemImage: "house.fill")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding()
                }
                .buttonStyle(.borderedProminent)
            }
            .padding()
        }
        .navigationBarBackButtonHidden()
        .onAppear {
            guard !saved else { return }
            saved = true
            viewModel.saveSession()
            if let session = viewModel.savedSession {
                Task { await healthKit.saveWorkout(session) }
            }
        }
    }

    private func timeString(_ seconds: Int) -> String {
        "Total: \(seconds / 60)m \(seconds % 60)s"
    }
}
