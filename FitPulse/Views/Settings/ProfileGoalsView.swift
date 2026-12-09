//
//  ProfileGoalsView.swift
//  FitPulse
//
//  Lets the user enter body parameters (current weight, target weight, height,
//  age, sex, activity level, goal, health notes/injuries) and automatically
//  calculates accurate calorie/protein/carb/fat targets from them.
//  Target weight is persisted to the user profile and synced.
//

import SwiftUI

struct ProfileGoalsView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(\.dismiss) private var dismiss

    @State private var weightKg: Double
    @State private var targetWeightKg: Double
    @State private var heightCm: Double
    @State private var age: Int
    @State private var sex: BiologicalSex
    @State private var activityLevel: ActivityLevel
    @State private var goal: WeightGoal
    @State private var healthNotes: String
    @State private var didApply = false

    init(nutrition: NutritionStore) {
        let profile = nutrition.profile ?? .defaultProfile
        _weightKg = State(initialValue: profile.weightKg)
        _targetWeightKg = State(initialValue: profile.targetWeightKg)
        _heightCm = State(initialValue: profile.heightCm)
        _age = State(initialValue: profile.age)
        _sex = State(initialValue: profile.sex)
        _activityLevel = State(initialValue: profile.activityLevel)
        _goal = State(initialValue: profile.goal)
        _healthNotes = State(initialValue: profile.healthNotes)
    }

    private var currentProfile: UserProfile {
        UserProfile(
            weightKg: weightKg,
            targetWeightKg: targetWeightKg,
            heightCm: heightCm,
            age: age,
            sex: sex,
            activityLevel: activityLevel,
            goal: goal,
            healthNotes: healthNotes
        )
    }

    var body: some View {
        Form {
            Section("Body Parameters") {
                WeightInputRow(title: "Current Weight", weightKg: $weightKg)
                WeightInputRow(title: "Target Weight", weightKg: $targetWeightKg)
                HeightInputRow(heightCm: $heightCm)
                Stepper(value: $age, in: 13...100) {
                    LabeledContent("Age", value: "\(age)")
                }
                Picker("Sex", selection: $sex) {
                    ForEach(BiologicalSex.allCases) { s in Text(s.label).tag(s) }
                }
                Picker("Activity Level", selection: $activityLevel) {
                    ForEach(ActivityLevel.allCases) { level in Text(level.label).tag(level) }
                }
                Picker("Goal", selection: $goal) {
                    ForEach(WeightGoal.allCases) { g in Text(g.label).tag(g) }
                }
            }

            Section {
                TextField("Injuries, conditions, dietary requirements...", text: $healthNotes, axis: .vertical)
                    .lineLimit(2...4)
            } header: {
                Text("Health Notes & Coach Context")
            } footer: {
                Text("Your AI Coach reads these notes and automatically personalizes workout routines and chat advice around your injuries and requirements.")
            }

            Section {
                LabeledContent("BMR", value: "\(Int(currentProfile.bmr.rounded())) kcal/day")
                LabeledContent("TDEE", value: "\(Int(currentProfile.tdee.rounded())) kcal/day")
                LabeledContent("Calorie Goal", value: "\(currentProfile.calculatedCalorieGoal) kcal")
                LabeledContent("Protein Goal", value: "\(currentProfile.calculatedProteinGoalG) g")
                LabeledContent("Carb Goal", value: "\(currentProfile.calculatedCarbGoalG) g")
                LabeledContent("Fat Goal", value: "\(currentProfile.calculatedFatGoalG) g")
            } header: {
                Text("Calculated")
            } footer: {
                Text("BMR uses the Mifflin-St Jeor equation. TDEE scales BMR by your activity level. Goals are TDEE adjusted for your weight goal, split into protein (1.8 g/kg), fat (25% of calories), and carbs (the remainder).")
            }

            Section {
                Button("Apply These Goals") {
                    nutrition.profile = currentProfile
                    nutrition.applyCalculatedGoals()
                    didApply = true
                    dismiss()
                }
                .fontWeight(.semibold)
            }
        }
        .navigationTitle("Calculate Goals")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear {
            // Persist the entered parameters even if the user backs out
            // without tapping Apply, so the form remembers them next time.
            if !didApply {
                nutrition.profile = currentProfile
            }
        }
    }
}
