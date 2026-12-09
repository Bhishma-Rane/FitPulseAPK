//
//  DashboardTrends.swift
//  WorkoutTracker
//
//  Calculates the Apple Health-style "Highlights" on the Dashboard: for each
//  metric, this period's value, how it compares with the previous period, a
//  one-line plain-English summary, and the daily series behind the chart.
//  No HealthKit and no views in here — it only crunches the numbers it's
//  handed, so it's easy to test.
//

import Foundation
import SwiftUI

struct DailyValue: Identifiable, Hashable {
    /// Start of the day.
    let date: Date
    let value: Double
    var id: Date { date }
}

enum TrendRange: Int, CaseIterable, Identifiable {
    case week = 7
    case month = 30

    var id: Int { rawValue }
    var days: Int { rawValue }
    var label: String { self == .week ? "7 Days" : "30 Days" }
}

struct Highlight: Identifiable {
    enum Kind: String { case workouts, calories, protein, steps, weight }
    enum ChartStyle { case bars, line }
    enum Direction { case up, down, flat }

    let kind: Kind
    let title: String
    let icon: String
    let tint: Color
    let headline: String
    let detail: String
    /// Short change label for the chip, e.g. "+8%" or "−0.8 kg".
    let deltaText: String?
    let direction: Direction
    /// true = moving the right way (green), false = worth a look (orange), nil = neutral.
    let improving: Bool?
    let series: [DailyValue]
    let goal: Double?
    let chartStyle: ChartStyle
    let domain: ClosedRange<Date>

    var id: String { kind.rawValue }
}

enum DashboardTrends {

    static func highlights(
        range: TrendRange,
        sessions: [WorkoutSession],
        nutrition: NutritionStore,
        steps: [DailyValue],
        weights: [DailyValue],
        now: Date = Date(),
        calendar: Calendar = .current
    ) -> [Highlight] {
        let window = Window(count: range.days, now: now, calendar: calendar)
        var result = [workouts(window: window, sessions: sessions, calendar: calendar)]
        if let h = calories(window: window, nutrition: nutrition) { result.append(h) }
        if let h = protein(window: window, nutrition: nutrition) { result.append(h) }
        if let h = stepsHighlight(window: window, steps: steps) { result.append(h) }
        if let h = weightHighlight(window: window, weights: weights) { result.append(h) }
        return result
    }

    // MARK: - Window

    /// The current period (the last N days, ending today) and the N days before it.
    private struct Window {
        let days: [Date]
        let previousDays: [Date]
        /// Chart x-range: first day through the start of tomorrow.
        let domain: ClosedRange<Date>

        init(count: Int, now: Date, calendar: Calendar) {
            let today = calendar.startOfDay(for: now)
            func day(_ offset: Int) -> Date {
                calendar.date(byAdding: .day, value: offset, to: today) ?? today
            }
            days = (0..<count).map { day(-(count - 1) + $0) }
            previousDays = (0..<count).map { day(-(2 * count - 1) + $0) }
            domain = days[0]...day(1)
        }
    }

    // MARK: - Workouts

    private static func workouts(window: Window, sessions: [WorkoutSession], calendar: Calendar) -> Highlight {
        func perDay(_ days: [Date]) -> [DailyValue] {
            days.map { day in
                DailyValue(date: day, value: Double(sessions.filter { calendar.isDate($0.date, inSameDayAs: day) }.count))
            }
        }
        let current = perDay(window.days)
        let count = Int(current.reduce(0) { $0 + $1.value })
        let previousCount = Int(perDay(window.previousDays).reduce(0) { $0 + $1.value })
        let minutes = sessions
            .filter { session in window.days.contains { calendar.isDate(session.date, inSameDayAs: $0) } }
            .reduce(0) { $0 + $1.durationSeconds } / 60

        let n = window.days.count
        let diff = count - previousCount
        let detail: String
        if count == 0 {
            detail = "No workouts in the last \(n) days. Pick a day in the Workout tab to get going."
        } else {
            let noun = previousCount == 1 ? "workout" : "workouts"
            detail = "\(minutes) min of training in the last \(n) days, compared with \(previousCount) \(noun) in the \(n) days before."
        }

        return Highlight(
            kind: .workouts,
            title: "Workouts",
            icon: "figure.strengthtraining.traditional",
            tint: .green,
            headline: "\(count) \(count == 1 ? "workout" : "workouts")",
            detail: detail,
            deltaText: diff == 0 ? nil : "\(diff > 0 ? "+" : "−")\(abs(diff))",
            direction: diff > 0 ? .up : (diff < 0 ? .down : .flat),
            improving: diff > 0 ? true : (diff < 0 ? false : nil),
            series: current,
            goal: nil,
            chartStyle: .bars,
            domain: window.domain
        )
    }

    // MARK: - Nutrition

    private static func nutritionSeries(
        days: [Date],
        nutrition: NutritionStore,
        value: (FoodMacros) -> Double
    ) -> (points: [DailyValue], average: Double?) {
        var points: [DailyValue] = []
        for day in days where !nutrition.entries(on: day).isEmpty {
            points.append(DailyValue(date: day, value: value(nutrition.totals(on: day))))
        }
        let average = points.isEmpty ? nil : points.reduce(0) { $0 + $1.value } / Double(points.count)
        return (points, average)
    }

    private static func calories(window: Window, nutrition: NutritionStore) -> Highlight? {
        let current = nutritionSeries(days: window.days, nutrition: nutrition) { $0.calories }
        guard let average = current.average else { return nil }
        let previous = nutritionSeries(days: window.previousDays, nutrition: nutrition) { $0.calories }

        let goal = Double(nutrition.dailyCalorieGoal)
        let logged = current.points.count
        var detail = "Averaged across \(logged) logged \(logged == 1 ? "day" : "days")"
        if goal > 0 {
            detail += ", \(Int((average / goal * 100).rounded()))% of your \(Int(goal).formatted()) kcal goal"
        }
        detail += "."

        let change = percentChange(average, previous.average)
        return Highlight(
            kind: .calories,
            title: "Calories",
            icon: "flame.fill",
            tint: .orange,
            headline: "\(Int(average.rounded()).formatted()) kcal/day",
            detail: detail,
            deltaText: change.map(percentText),
            direction: change.map { direction($0) } ?? .flat,
            improving: nil,
            series: current.points,
            goal: goal > 0 ? goal : nil,
            chartStyle: .bars,
            domain: window.domain
        )
    }

    private static func protein(window: Window, nutrition: NutritionStore) -> Highlight? {
        let current = nutritionSeries(days: window.days, nutrition: nutrition) { $0.proteinG }
        guard let average = current.average else { return nil }
        let previous = nutritionSeries(days: window.previousDays, nutrition: nutrition) { $0.proteinG }

        let goal = Double(nutrition.proteinGoalG)
        let logged = current.points.count
        let hits = current.points.filter { $0.value >= goal }.count
        let detail = goal > 0
            ? "You reached your \(Int(goal)) g goal on \(hits) of \(logged) logged \(logged == 1 ? "day" : "days")."
            : "Averaged across \(logged) logged \(logged == 1 ? "day" : "days")."

        let change = percentChange(average, previous.average)
        return Highlight(
            kind: .protein,
            title: "Protein",
            icon: "fish.fill",
            tint: .red,
            headline: "\(Int(average.rounded())) g/day",
            detail: detail,
            deltaText: change.map(percentText),
            direction: change.map { direction($0) } ?? .flat,
            improving: nil,
            series: current.points,
            goal: goal > 0 ? goal : nil,
            chartStyle: .bars,
            domain: window.domain
        )
    }

    // MARK: - Apple Health series

    private static func stepsHighlight(window: Window, steps: [DailyValue]) -> Highlight? {
        let current = steps.filter { window.domain.contains($0.date) }
        guard !current.isEmpty else { return nil }
        let previous = steps.filter { $0.date >= window.previousDays[0] && $0.date < window.days[0] }

        let average = current.reduce(0) { $0 + $1.value } / Double(current.count)
        let previousAverage = previous.isEmpty ? nil : previous.reduce(0) { $0 + $1.value } / Double(previous.count)
        let best = current.map(\.value).max() ?? 0
        let change = percentChange(average, previousAverage)

        var improving: Bool?
        if let change {
            if change > 0.5 {
                improving = true
            } else if change < -0.5 {
                improving = false
            }
        }

        return Highlight(
            kind: .steps,
            title: "Steps",
            icon: "figure.walk",
            tint: .teal,
            headline: "\(Int(average.rounded()).formatted()) steps/day",
            detail: "Your best day was \(Int(best.rounded()).formatted()) steps in the last \(window.days.count) days.",
            deltaText: change.map(percentText),
            direction: change.map { direction($0) } ?? .flat,
            improving: improving,
            series: current,
            goal: nil,
            chartStyle: .bars,
            domain: window.domain
        )
    }

    private static func weightHighlight(window: Window, weights: [DailyValue]) -> Highlight? {
        let current = weights.filter { window.domain.contains($0.date) }
        guard let first = current.first, let latest = current.last else { return nil }

        let n = window.days.count
        var detail = "Add more weigh-ins to see a trend."
        var deltaText: String?
        var direction = Highlight.Direction.flat

        if current.count >= 2 {
            let change = latest.value - first.value
            if abs(change) < 0.05 {
                detail = "Your weight has been steady over the last \(n) days."
            } else {
                detail = "\(change < 0 ? "Down" : "Up") \(weightText(abs(change))) over the last \(n) days."
                deltaText = (change < 0 ? "−" : "+") + weightText(abs(change))
                direction = change < 0 ? .down : .up
            }
        }

        return Highlight(
            kind: .weight,
            title: "Weight",
            icon: "scalemass.fill",
            tint: .blue,
            headline: weightText(latest.value),
            detail: detail,
            deltaText: deltaText,
            direction: direction,
            improving: nil,
            series: current,
            goal: nil,
            chartStyle: .line,
            domain: window.domain
        )
    }

    // MARK: - Formatting helpers

    /// Honors the kg/lb choice the user made in the body-parameters form.
    private static func weightText(_ kg: Double) -> String {
        if UserDefaults.standard.string(forKey: "weightInputUnit") == "lb" {
            return String(format: "%.1f lb", kg / 0.45359237)
        }
        return String(format: "%.1f kg", kg)
    }

    private static func percentChange(_ current: Double, _ previous: Double?) -> Double? {
        guard let previous, previous > 0 else { return nil }
        return (current - previous) / previous * 100
    }

    private static func percentText(_ percent: Double) -> String {
        abs(percent) < 0.5 ? "0%" : String(format: "%+.0f%%", percent)
    }

    private static func direction(_ percent: Double) -> Highlight.Direction {
        percent > 0.5 ? .up : (percent < -0.5 ? .down : .flat)
    }
}
