//
//  DaySelectView.swift
//  WorkoutTracker
//
//  A tappable weekly grid for picking a day's workout.
//

import SwiftUI

struct DaySelectView: View {
    @Environment(WorkoutStore.self) private var store

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header

                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(store.week) { day in
                        NavigationLink(value: day.id) {
                            DayCard(day: day, isToday: isToday(day.id))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .tutorialTarget(.workoutDays)
            }
            .padding()
        }
        .navigationTitle("Workout")
        .navigationDestination(for: Int.self) { dayId in
            if let day = store.week.first(where: { $0.id == dayId }) {
                RoutineDetailView(day: day)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("This Week")
                .font(.largeTitle.bold())
            HStack(spacing: 8) {
                StatChip(icon: "flame.fill", label: "\(store.currentStreak) day streak", tint: .orange)
                StatChip(icon: "checkmark.seal.fill", label: "\(store.history.count) sessions logged", tint: .green)
            }
        }
    }

    private func isToday(_ dayId: Int) -> Bool {
        Calendar.current.component(.weekday, from: Date()) - 1 == dayId
    }
}

private struct DayCard: View {
    let day: DayPlan
    let isToday: Bool

    /// The plan's own name (e.g. "Monday \u{2013} Pull") if it's more specific
    /// than the bare weekday, shown as a subtitle under the weekday badge.
    private var splitLabel: String? {
        let generic = DayPlan.weekdaySymbol(for: day.id)
        guard day.dayName != generic, !day.dayName.isEmpty else { return nil }
        return day.dayName
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(DayPlan.weekdaySymbol(for: day.id))
                    .font(.headline)
                Spacer()
                if isToday {
                    Text("Today")
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.accentColor, in: Capsule())
                        .foregroundStyle(.white)
                }
            }

            if let splitLabel {
                Text(splitLabel)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                    .lineLimit(1)
            }

            if day.isRestDay {
                Label("Rest day", systemImage: "moon.zzz.fill")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                Text("\(day.exercises.count) exercise\(day.exercises.count == 1 ? "" : "s")")
                    .font(.subheadline.weight(.semibold))
                Text("\(day.totalSets) total sets")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)

            Image(systemName: day.isRestDay ? "bed.double.fill" : "figure.strengthtraining.traditional")
                .font(.title2)
                .foregroundStyle(day.isRestDay ? .secondary : Color.accentColor)
        }
        .frame(height: 130, alignment: .top)
        .cardStyle()
    }
}
