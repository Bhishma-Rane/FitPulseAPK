//
//  ExerciseInfoSheet.swift
//  WorkoutTracker
//
//  A sheet showing an exercise's how-to instructions.
//

import SwiftUI

struct ExerciseInfoSheet: View {
    let exercise: Exercise
    @Environment(\.dismiss) private var dismiss

    private var libraryMatch: LibraryExercise? {
        ExerciseLibrary.match(for: exercise.name)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: exercise.mode.systemImage)
                            .font(.title)
                            .foregroundStyle(exercise.mode.tint)
                        VStack(alignment: .leading) {
                            Text(exercise.name).font(.title2.bold())
                            Text("\(exercise.setsLabel) \u{2022} \(exercise.targetLabel)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if let match = libraryMatch {
                        AnimatedExerciseImageView(urls: match.imageURLs)
                    }

                    Text(exercise.info)
                        .font(.body)
                        .foregroundStyle(.primary)

                    if let match = libraryMatch, !match.instructions.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Step by Step")
                                .font(.headline)
                            ForEach(Array(match.instructions.enumerated()), id: \.offset) { index, step in
                                HStack(alignment: .top, spacing: 8) {
                                    Text("\(index + 1).")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                    Text(step)
                                        .font(.subheadline)
                                }
                            }
                        }
                    }
                }
                .padding()
            }
            .navigationTitle("How To")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
