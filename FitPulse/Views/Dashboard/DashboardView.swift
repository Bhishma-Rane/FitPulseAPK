//
//  DashboardView.swift
//  WorkoutTracker
//
//  The home tab: a personalized overview combining today's nutrition,
//  workout streak, and Apple Health stats (steps/energy/heart rate/weight)
//  in one place, plus profile greeting with the user's name and photo.
//

import SwiftUI

struct DashboardView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(ProfileStore.self) private var profile
    @Environment(HealthKitManager.self) private var healthKit

    var body: some View {
        @Bindable var healthKit = healthKit

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    greeting

                    quickStatsRow

                    TrendsSection()

                    nutritionCard

                    if !healthKit.isHealthDataAvailable {
                        EmptyView()
                    } else if !healthKit.isAuthorized {
                        connectHealthCard(healthKit: healthKit)
                    } else {
                        healthStatsCard(healthKit: healthKit)
                        Toggle(isOn: $healthKit.syncEnabled) {
                            Label("Sync workouts & meals to Health", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .cardStyle()
                    }

                    if let error = healthKit.lastError {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                .padding()
            }
            .navigationTitle("Dashboard")
            .refreshable {
                await healthKit.refreshSnapshot()
                await healthKit.refreshTrends()
            }
            .task {
                if healthKit.isAuthorized {
                    await healthKit.refreshSnapshot()
                    await healthKit.refreshTrends()
                }
            }
        }
    }

    private var greeting: some View {
        HStack(spacing: 14) {
            AvatarView(diameter: 54)
            VStack(alignment: .leading, spacing: 2) {
                Text(profile.displayName.isEmpty ? "Welcome back" : "Hi, \(profile.displayName)")
                    .font(.title2.bold())
                Text(Date().formatted(date: .complete, time: .omitted))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
    }

    private var quickStatsRow: some View {
        HStack(spacing: 12) {
            MiniStat(title: "Streak", value: "\(workoutStore.currentStreak)d", icon: "flame.fill", tint: .orange)
            MiniStat(title: "Sessions", value: "\(workoutStore.history.count)", icon: "checkmark.seal.fill", tint: .green)
            MiniStat(title: "Calories Today", value: "\(Int(nutrition.totals(on: Date()).calories))", icon: "fork.knife", tint: .red)
        }
    }

    private var nutritionCard: some View {
        let totals = nutrition.totals(on: Date())
        return VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Today's Nutrition")
            HStack(spacing: 20) {
                ZStack {
                    ProgressRing(progress: totals.calories / Double(max(nutrition.dailyCalorieGoal, 1)), lineWidth: 12, tint: .orange)
                        .frame(width: 90, height: 90)
                    VStack {
                        Text("\(Int(totals.calories))").font(.headline)
                        Text("/ \(nutrition.dailyCalorieGoal)").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                VStack(alignment: .leading, spacing: 6) {
                    dashboardMacroLine("Protein", value: totals.proteinG, goal: nutrition.proteinGoalG, tint: .red)
                    dashboardMacroLine("Carbs", value: totals.carbsG, goal: nutrition.carbGoalG, tint: .green)
                    dashboardMacroLine("Fat", value: totals.fatG, goal: nutrition.fatGoalG, tint: .yellow)
                }
            }
        }
        .cardStyle()
    }

    private func dashboardMacroLine(_ label: String, value: Double, goal: Int, tint: Color) -> some View {
        HStack {
            Circle().fill(tint).frame(width: 8, height: 8)
            Text(label).font(.caption)
            Spacer()
            Text("\(Int(value)) / \(goal)g").font(.caption).foregroundStyle(.secondary)
        }
    }

    private func connectHealthCard(healthKit: HealthKitManager) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Connect Apple Health", systemImage: "heart.fill").font(.headline).foregroundStyle(.pink)
            Text("See steps, active energy, and heart rate right here.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Button("Connect") {
                Task { await healthKit.requestAuthorization() }
            }
            .buttonStyle(.borderedProminent)
        }
        .cardStyle()
    }

    private func healthStatsCard(healthKit: HealthKitManager) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "Apple Health")
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                MiniStat(title: "Steps", value: healthKit.snapshot.steps.map { "\($0)" } ?? "—", icon: "figure.walk", tint: .green)
                MiniStat(title: "Active Energy", value: healthKit.snapshot.activeEnergyKcal.map { "\($0) kcal" } ?? "—", icon: "flame.fill", tint: .orange)
                MiniStat(title: "Heart Rate", value: healthKit.snapshot.restingHeartRate.map { "\($0) bpm" } ?? "—", icon: "heart.fill", tint: .red)
                MiniStat(title: "Weight", value: healthKit.snapshot.weightKg.map { String(format: "%.1f kg", $0) } ?? "—", icon: "scalemass.fill", tint: .blue)
            }
        }
        .cardStyle()
    }
}

private struct MiniStat: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(tint)
            Text(value).font(.subheadline.bold())
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .cardStyle(cornerRadius: 16, padding: 0)
    }
}
