//
//  ChatView.swift
//  FitPulse
//
//  Coach Chat: AI coach tailored to the user's real workout routine,
//  completed workouts, logged meals, day of the week, health conditions,
//  and target goals.
//

import SwiftUI

struct ChatView: View {
    @Environment(ChatStore.self) private var chat
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(XPManager.self) private var xpManager
    @State private var draft = ""
    @State private var showClearConfirm = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            if chat.messages.isEmpty {
                                ContentUnavailableView(
                                    "Ask Your Coach",
                                    systemImage: "bubble.left.and.bubble.right.fill",
                                    description: Text("Ask about your workout plan, form tips, logged meals, recovery, or adjustments.")
                                )
                                .padding(.top, 40)
                            }
                            ForEach(chat.messages) { message in
                                ChatBubble(message: message)
                                    .id(message.id)
                            }
                            if chat.isSending {
                                HStack {
                                    ProgressView()
                                    Text("Thinking…").font(.caption).foregroundStyle(.secondary)
                                }
                                .padding(.leading, 8)
                            }
                        }
                        .padding()
                    }
                    .onChange(of: chat.messages.count) {
                        if let last = chat.messages.last {
                            withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                        }
                    }
                }

                if let error = chat.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal)
                }

                HStack(spacing: 10) {
                    TextField("Ask a question…", text: $draft, axis: .vertical)
                        .lineLimit(1...4)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        send()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty || chat.isSending)
                }
                .padding()
            }
            .navigationTitle("Coach Chat")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Clear", role: .destructive) { showClearConfirm = true }
                        .disabled(chat.messages.isEmpty)
                }
            }
            .confirmationDialog("Clear this conversation?", isPresented: $showClearConfirm, titleVisibility: .visible) {
                Button("Clear", role: .destructive) { chat.clear() }
            }
        }
    }

    private func send() {
        let text = draft
        draft = ""
        Task { await chat.send(text, contextSummary: contextSummary()) }
    }

    private func contextSummary() -> String {
        let now = Date()
        let cal = Calendar.current
        let dayFormatter = DateFormatter()
        dayFormatter.dateFormat = "EEEE, MMMM d, yyyy"
        let todayStr = dayFormatter.string(from: now)

        let weekdayFormatter = DateFormatter()
        weekdayFormatter.dateFormat = "EEEE"
        let currentDayOfWeek = weekdayFormatter.string(from: now)

        var lines: [String] = []

        // 1. Time & Date Context
        lines.append("Current Date: \(todayStr) (\(currentDayOfWeek)).")

        // 2. User Profile, Goals & Health Requirements
        if let profile = nutrition.profile {
            lines.append("""
            User Profile:
            - Weight: \(String(format: "%.1f", profile.weightKg)) kg (Target Weight: \(String(format: "%.1f", profile.targetWeightKg)) kg)
            - Height: \(Int(profile.heightCm)) cm, Age: \(profile.age), Sex: \(profile.sex.label)
            - Activity Level: \(profile.activityLevel.label)
            - Fitness Goal: \(profile.goal.label)
            - BMI: \(String(format: "%.1f", profile.bmi)) (\(profile.bmiCategory)), BMR: \(Int(profile.bmr)) kcal, TDEE: \(Int(profile.tdee)) kcal
            - Health Notes / Specific Requirements: \(profile.healthNotes.isEmpty ? "None specified" : profile.healthNotes)
            """)
        }

        // 3. Nutrition Goals & Today's Meals Status
        let todayTotals = nutrition.totals(on: now)
        let todayEntries = nutrition.entries(on: now)
        lines.append("""
        Nutrition Goals:
        - Daily Calories: \(nutrition.dailyCalorieGoal) kcal
        - Protein Target: \(nutrition.proteinGoalG)g, Carbs: \(nutrition.carbGoalG)g, Fat: \(nutrition.fatGoalG)g
        Logged Today (\(currentDayOfWeek)):
        - Total so far: \(Int(todayTotals.calories)) kcal, \(Int(todayTotals.proteinG))g protein, \(Int(todayTotals.carbsG))g carbs, \(Int(todayTotals.fatG))g fat.
        """)

        if todayEntries.isEmpty {
            lines.append("No meals have been logged yet today.")
        } else {
            let mealsGrouped = Dictionary(grouping: todayEntries, by: { $0.mealType })
            for meal in MealType.allCases {
                if let entries = mealsGrouped[meal], !entries.isEmpty {
                    let descriptions = entries.map { "\($0.description) (\(Int($0.macros.calories)) kcal, \(Int($0.macros.proteinG))g P)" }.joined(separator: ", ")
                    lines.append("  * \(meal.rawValue): \(descriptions)")
                } else {
                    lines.append("  * \(meal.rawValue): Not logged yet")
                }
            }
        }

        // Recent logged meals from the past 3 days
        let past3Days = (1...3).compactMap { cal.date(byAdding: .day, value: -$0, to: now) }
        var pastMealsSummary: [String] = []
        for pastDate in past3Days {
            let dayName = weekdayFormatter.string(from: pastDate)
            let entries = nutrition.entries(on: pastDate)
            if !entries.isEmpty {
                let items = entries.map { "\($0.mealType.rawValue): \($0.description) (\(Int($0.macros.calories)) kcal)" }.joined(separator: "; ")
                pastMealsSummary.append("\(dayName): \(items)")
            }
        }
        if !pastMealsSummary.isEmpty {
            lines.append("Recent meals logged (past days): " + pastMealsSummary.joined(separator: " | "))
        }

        // 4. Workout Plan & Completion Status
        let currentStreak = workoutStore.currentStreak
        let totalSessions = workoutStore.history.count
        lines.append("Workout Stats: Current streak: \(currentStreak) day(s), Total completed workouts: \(totalSessions).")

        // Check if workout was completed today
        let completedToday = workoutStore.history.filter { cal.isDate($0.date, inSameDayAs: now) }
        if completedToday.isEmpty {
            lines.append("Workout completed today: NO (Not yet completed).")
        } else {
            let completedNames = completedToday.map { $0.dayName }.joined(separator: ", ")
            lines.append("Workout completed today: YES (\(completedNames)).")
        }

        // Full weekly workout plan
        lines.append("User's Weekly Workout Routine:")
        for day in workoutStore.week {
            let exList = day.exercises.map { "\($0.name) (\($0.setsLabel))" }.joined(separator: ", ")
            lines.append("  - \(day.dayName): \(day.isRestDay ? "Rest Day" : (exList.isEmpty ? "No exercises" : exList))")
        }

        // Recent workout history (last 5 sessions)
        let recentWorkouts = workoutStore.history.prefix(5)
        if !recentWorkouts.isEmpty {
            let historyStrs = recentWorkouts.map {
                let d = dayFormatter.string(from: $0.date)
                return "\($0.dayName) on \(d)"
            }.joined(separator: ", ")
            lines.append("Recent completed workout history: \(historyStrs).")
        }

        // 5. Gamification Context
        lines.append("Athlete Level: \(xpManager.level), Total XP: \(xpManager.totalXP), Weekly XP: \(xpManager.weeklyXP).")

        return lines.joined(separator: "\n")
    }
}

private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == "user" { Spacer(minLength: 40) }
            Text(message.text)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(message.role == "user" ? Color.accentColor : Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
                .foregroundStyle(message.role == "user" ? .white : .primary)
            if message.role != "user" { Spacer(minLength: 40) }
        }
    }
}
