//
//  SessionDetailView.swift
//  WorkoutTracker
//
//  Detailed report for a single completed workout session: which exercises
//  were done, when the session started/ended, and every set's result.
//

import SwiftUI

struct SessionDetailView: View {
    let session: WorkoutSession

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                timingCard
                exercisesSection
            }
            .padding()
        }
        .navigationTitle(session.dayName)
        .navigationBarTitleDisplayMode(.large)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(session.date.formatted(date: .complete, time: .omitted))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                StatChip(icon: "checkmark.seal.fill", label: "\(session.exerciseCount) exercises", tint: .green)
                StatChip(icon: "square.stack.3d.up.fill", label: "\(session.setLogs.count) sets", tint: .blue)
                StatChip(icon: "clock.fill", label: session.durationLabel, tint: .orange)
            }
        }
    }

    private var timingCard: some View {
        VStack(spacing: 0) {
            LabeledContent("Started") {
                Text(session.startDate.formatted(date: .omitted, time: .standard))
            }
            Divider().padding(.vertical, 8)
            LabeledContent("Ended") {
                Text(session.endDate.formatted(date: .omitted, time: .standard))
            }
            Divider().padding(.vertical, 8)
            LabeledContent("Total Duration") {
                Text(session.durationLabel)
            }
        }
        .cardStyle()
    }

    private var exercisesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Exercises")
            ForEach(session.setLogsByExercise) { group in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 10) {
                        Image(systemName: group.mode.systemImage)
                            .foregroundStyle(group.mode.tint)
                        Text(group.exerciseName)
                            .font(.headline)
                        Spacer()
                        Text("\(group.sets.count) sets")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(group.sets) { set in
                        HStack {
                            Text("Set \(set.setNumber)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Spacer()
                            Text(set.resultLabel)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                }
                .cardStyle(cornerRadius: 16)
            }
        }
    }
}
