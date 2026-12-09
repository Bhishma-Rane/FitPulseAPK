//
//  TrendsSection.swift
//  WorkoutTracker
//
//  Apple Health-style "Highlights" for the Dashboard: one card per metric
//  with a headline number, a change chip versus the previous period, a
//  plain-English sentence, and a small chart. A 7/30-day switch changes the
//  window for every card at once.
//

import SwiftUI
import Charts

struct TrendsSection: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(HealthKitManager.self) private var healthKit

    @State private var range: TrendRange = .week

    private var highlights: [Highlight] {
        DashboardTrends.highlights(
            range: range,
            sessions: workoutStore.history,
            nutrition: nutrition,
            steps: healthKit.isAuthorized ? healthKit.stepHistory : [],
            weights: healthKit.isAuthorized ? healthKit.weightHistory : []
        )
    }

    var body: some View {
        let items = highlights
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Highlights")
                    .font(.title2.bold())
                Spacer()
                Picker("Range", selection: $range) {
                    ForEach(TrendRange.allCases) { r in Text(r.label).tag(r) }
                }
                .pickerStyle(.segmented)
                .frame(width: 190)
            }

            ForEach(items) { highlight in
                HighlightCard(highlight: highlight, range: range)
                    // The guided tour spotlights the first card as the example.
                    .tutorialTarget(.highlights, enabled: highlight.id == items.first?.id)
            }

            if nutrition.entries.isEmpty {
                Text("Log meals in the Nutrition tab to unlock calorie and protein trends.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct HighlightCard: View {
    let highlight: Highlight
    let range: TrendRange

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(highlight.title, systemImage: highlight.icon)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(highlight.tint)
                Spacer()
                if let delta = highlight.deltaText {
                    deltaChip(delta)
                }
            }

            Text(highlight.headline)
                .font(.title2.weight(.bold))
                .fontDesign(.rounded)

            Text(highlight.detail)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            chart
        }
        .cardStyle()
    }

    private func deltaChip(_ text: String) -> some View {
        let color: Color = highlight.improving == true ? .green : (highlight.improving == false ? .orange : .secondary)
        let arrow: String = switch highlight.direction {
        case .up: "arrow.up.right"
        case .down: "arrow.down.right"
        case .flat: "arrow.right"
        }
        return Label(text, systemImage: arrow)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
            .foregroundStyle(color)
    }

    @ViewBuilder
    private var chart: some View {
        if !highlight.series.isEmpty {
            Chart {
                if highlight.chartStyle == .bars {
                    ForEach(highlight.series) { point in
                        BarMark(
                            x: .value("Day", point.date, unit: .day),
                            y: .value(highlight.title, point.value)
                        )
                        .foregroundStyle(highlight.tint.gradient)
                        .cornerRadius(3)
                    }
                } else {
                    ForEach(highlight.series) { point in
                        LineMark(
                            x: .value("Day", point.date, unit: .day),
                            y: .value(highlight.title, point.value)
                        )
                        .foregroundStyle(highlight.tint)
                        .interpolationMethod(.catmullRom)
                        PointMark(
                            x: .value("Day", point.date, unit: .day),
                            y: .value(highlight.title, point.value)
                        )
                        .foregroundStyle(highlight.tint)
                        .symbolSize(range == .week ? 36 : 12)
                    }
                }
                if let goal = highlight.goal {
                    RuleMark(y: .value("Goal", goal))
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 3]))
                        .foregroundStyle(.secondary)
                }
            }
            .chartXScale(domain: highlight.domain)
            .chartYScale(domain: yDomain)
            .chartXAxis {
                if range == .week {
                    AxisMarks(values: .stride(by: .day)) { _ in
                        AxisValueLabel(format: .dateTime.weekday(.narrow), centered: true)
                    }
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 84)
        }
    }

    private var yDomain: ClosedRange<Double> {
        let values = highlight.series.map(\.value) + (highlight.goal.map { [$0] } ?? [])
        let low = values.min() ?? 0
        let high = values.max() ?? 1
        if highlight.chartStyle == .bars {
            return 0...max(high * 1.15, 1)
        }
        let pad = max((high - low) * 0.3, 0.5)
        return (low - pad)...(high + pad)
    }
}
