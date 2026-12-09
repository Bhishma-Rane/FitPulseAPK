//
//  NutritionHomeView.swift
//  WorkoutTracker
//
//  Today's food diary, grouped by meal, backed by NutritionStore. Food is
//  added by typing it in directly or via Gemini AI quick-fill (photo or
//  description) — there's no USDA/external food-database search.
//

import SwiftUI

struct NutritionHomeView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(TutorialManager.self) private var tutorial
    @State private var selectedDate = Date()
    @State private var customFoodMeal: MealType?
    @State private var showCSVImport = false

    private var totals: FoodMacros { nutrition.totals(on: selectedDate) }

    private let meals = MealType.allCases.sorted { $0.sortOrder < $1.sortOrder }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    datePicker
                    macroSummary
                    ForEach(meals) { meal in
                        mealSection(meal)
                    }
                }
                .padding()
            }
            .navigationTitle("Nutrition")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button("Add Food", systemImage: "plus.circle") { customFoodMeal = suggestedMeal() }
                        Button("Import from CSV", systemImage: "square.and.arrow.down") { showCSVImport = true }
                    } label: {
                        Label("Add Food", systemImage: "plus")
                    }
                }
            }
            .sheet(item: $customFoodMeal, onDismiss: { tutorial.fire(.closedAddFood) }) { meal in
                CustomFoodView(logDate: selectedDate, initialMealType: meal)
            }
            .sheet(isPresented: $showCSVImport) {
                NutritionCSVImportView()
            }
        }
    }

    /// A reasonable default meal based on the time of day, used when adding
    /// food from the top toolbar rather than a specific meal section.
    private func suggestedMeal() -> MealType {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 4..<11: return .breakfast
        case 11..<15: return .lunch
        case 15..<21: return .dinner
        default: return .snack
        }
    }

    private var datePicker: some View {
        DatePicker("Date", selection: $selectedDate, displayedComponents: .date)
            .datePickerStyle(.compact)
            .labelsHidden()
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var macroSummary: some View {
        VStack(spacing: 16) {
            HStack(spacing: 24) {
                ZStack {
                    ProgressRing(
                        progress: totals.calories / Double(max(nutrition.dailyCalorieGoal, 1)),
                        lineWidth: 16,
                        tint: .orange
                    )
                    .frame(width: 130, height: 130)
                    VStack {
                        Text("\(Int(totals.calories))")
                            .font(.title2.bold())
                        Text("of \(nutrition.dailyCalorieGoal) kcal")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    macroRow("Protein", value: totals.proteinG, goal: nutrition.proteinGoalG, tint: .red)
                    macroRow("Carbs", value: totals.carbsG, goal: nutrition.carbGoalG, tint: .green)
                    macroRow("Fat", value: totals.fatG, goal: nutrition.fatGoalG, tint: .yellow)
                }
            }
        }
        .cardStyle()
    }

    private func macroRow(_ label: String, value: Double, goal: Int, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Circle().fill(tint).frame(width: 10, height: 10)
                Text(label).font(.subheadline)
                Spacer()
                Text("\(Int(value)) / \(goal) g").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            }
            LinearProgressBar(progress: value / Double(max(goal, 1)), tint: tint, height: 5)
        }
        .frame(width: 170)
    }

    private func mealSection(_ meal: MealType) -> some View {
        let entries = nutrition.entries(on: selectedDate, meal: meal)
        let mealTotal = nutrition.totals(on: selectedDate, meal: meal)

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(meal.label, systemImage: meal.systemImage)
                    .font(.headline)
                Spacer()
                if !entries.isEmpty {
                    Text("\(Int(mealTotal.calories)) kcal")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    customFoodMeal = meal
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
                // The guided tour spotlights the first meal's ⊕ button.
                .tutorialTarget(.addFood, enabled: meal == meals.first)
            }

            if entries.isEmpty {
                Text("Nothing logged for \(meal.label.lowercased()) yet.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                VStack(spacing: 0) {
                    ForEach(entries) { entry in
                        FoodEntryRow(entry: entry) {
                            nutrition.delete(entry)
                        }
                        if entry.id != entries.last?.id { Divider() }
                    }
                }
            }
        }
        .cardStyle()
    }
}

private struct FoodEntryRow: View {
    let entry: FoodLogEntry
    var onDelete: () -> Void

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Text(entry.description).font(.subheadline.weight(.medium))
                    if entry.isCustom {
                        Text("Custom")
                            .font(.caption2.weight(.semibold))
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.15), in: Capsule())
                            .foregroundStyle(Color.accentColor)
                    }
                }
                Text(entry.servingDescription)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text("\(Int(entry.macros.calories)) kcal")
                .font(.subheadline.weight(.semibold))
            Button(role: .destructive, action: onDelete) {
                Image(systemName: "minus.circle.fill")
                    .foregroundStyle(.red)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 8)
    }
}
