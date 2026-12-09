//
//  HistoryView.swift
//  WorkoutTracker
//
//  In-app workout history, stats, session detail, and a Share-sheet CSV export.
//

import SwiftUI
import Charts

struct HistoryView: View {
    @Environment(WorkoutStore.self) private var store
    @State private var csvURL: URL?

    private var weeklySetCounts: [(week: Date, sets: Int)] {
        let cal = Calendar.current
        let grouped = Dictionary(grouping: store.history) { session in
            cal.dateInterval(of: .weekOfYear, for: session.date)?.start ?? session.date
        }
        return grouped.map { (week: $0.key, sets: $0.value.reduce(0) { $0 + $1.setLogs.count }) }
            .sorted { $0.week < $1.week }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    statsRow
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                }

                if !weeklySetCounts.isEmpty {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            SectionHeader(title: "Weekly Volume")
                            Chart(weeklySetCounts, id: \.week) { point in
                                BarMark(
                                    x: .value("Week", point.week, unit: .weekOfYear),
                                    y: .value("Sets", point.sets)
                                )
                                .foregroundStyle(Color.accentColor.gradient)
                                .cornerRadius(6)
                            }
                            .frame(height: 180)
                        }
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                    }
                }

                Section {
                    if store.history.isEmpty {
                        ContentUnavailableView("No workouts yet", systemImage: "clock.arrow.circlepath",
                                                description: Text("Finish a workout and it'll show up here."))
                            .listRowSeparator(.hidden)
                    } else {
                        ForEach(store.history) { session in
                            NavigationLink {
                                SessionDetailView(session: session)
                            } label: {
                                SessionRow(session: session)
                            }
                            .swipeActions {
                                Button("Delete", role: .destructive) {
                                    store.deleteSession(session)
                                }
                            }
                        }
                    }
                } header: {
                    Text("Sessions")
                }
            }
            .listStyle(.plain)
            .navigationTitle("History")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Export CSV", systemImage: "square.and.arrow.up") {
                        exportCSV()
                    }
                    .disabled(store.history.isEmpty)
                }
            }
            .sheet(item: Binding(get: { csvURL.map(IdentifiableURL.init) }, set: { csvURL = $0?.url })) { wrapped in
                ShareSheet(items: [wrapped.url])
            }
        }
    }

    private var statsRow: some View {
        HStack(spacing: 12) {
            StatCard(title: "Sessions", value: "\(store.history.count)", icon: "checkmark.seal.fill", tint: .green)
            StatCard(title: "Streak", value: "\(store.currentStreak)d", icon: "flame.fill", tint: .orange)
            StatCard(title: "Total Sets", value: "\(store.history.reduce(0) { $0 + $1.setLogs.count })", icon: "square.stack.3d.up.fill", tint: .blue)
        }
        .padding(.vertical, 4)
    }

    private func exportCSV() {
        let csv = store.historyCSV()
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("workout_history.csv")
        try? csv.write(to: url, atomically: true, encoding: .utf8)
        csvURL = url
    }
}

private struct StatCard: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(value).font(.title3.bold())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .cardStyle(cornerRadius: 16, padding: 0)
    }
}

private struct SessionRow: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(session.dayName).font(.subheadline.weight(.semibold))
                Spacer()
                Text(session.date.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Text("\(session.exerciseCount) exercises \u{2022} \(session.setLogs.count) sets \u{2022} \(session.durationLabel)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 6)
    }
}

private struct IdentifiableURL: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

/// UIKit bridge for UIActivityViewController (the Share sheet).
struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
