//
//  AICoachView.swift
//  FitPulse
//
//  Enter a few body parameters and preferences; the app instantly (and
//  accurately) calculates BMI/BMR/TDEE/calorie & macro goals using the same
//  deterministic formulas as Settings > Calculate Goals, then asks the AI to
//  turn your preferences into a full 7-day workout routine you can preview
//  and apply.
//

import SwiftUI

struct AICoachView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(WorkoutStore.self) private var workoutStore

    // Body parameters
    @State private var weightKg: Double = 70
    @State private var targetWeightKg: Double = 70
    @State private var heightCm: Double = 170
    @State private var age: Int = 30
    @State private var sex: BiologicalSex = .male
    @State private var activityLevel: ActivityLevel = .moderate

    // Routine preferences
    @State private var prefs = RoutinePreferences()

    @State private var isGenerating = false
    @State private var generatedPlan: [DayPlan]?
    @State private var errorMessage: String?

    private var derivedGoal: WeightGoal {
        if targetWeightKg < weightKg - 1 { return .lose }
        if targetWeightKg > weightKg + 1 { return .gain }
        return .maintain
    }

    private var profile: UserProfile {
        UserProfile(
            weightKg: weightKg,
            targetWeightKg: targetWeightKg,
            heightCm: heightCm,
            age: age,
            sex: sex,
            activityLevel: activityLevel,
            goal: derivedGoal,
            healthNotes: nutrition.profile?.healthNotes ?? ""
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Body Parameters") {
                    Stepper(value: $weightKg, in: 30...250, step: 0.5) {
                        LabeledContent("Current Weight", value: String(format: "%.1f kg", weightKg))
                    }
                    Stepper(value: $targetWeightKg, in: 30...250, step: 0.5) {
                        LabeledContent("Target Weight", value: String(format: "%.1f kg", targetWeightKg))
                    }
                    Stepper(value: $heightCm, in: 100...230, step: 1) {
                        LabeledContent("Height", value: "\(Int(heightCm)) cm")
                    }
                    Stepper(value: $age, in: 13...100) {
                        LabeledContent("Age", value: "\(age)")
                    }
                    Picker("Sex", selection: $sex) {
                        ForEach(BiologicalSex.allCases) { s in Text(s.label).tag(s) }
                    }
                    Picker("Activity Level", selection: $activityLevel) {
                        ForEach(ActivityLevel.allCases) { level in Text(level.label).tag(level) }
                    }
                }

                Section {
                    LabeledContent("BMI", value: String(format: "%.1f", profile.bmi))
                    LabeledContent("Category", value: profile.bmiCategory)
                    LabeledContent("BMR", value: "\(Int(profile.bmr.rounded())) kcal/day")
                    LabeledContent("TDEE", value: "\(Int(profile.tdee.rounded())) kcal/day")
                    LabeledContent("Goal", value: derivedGoal.label)
                    LabeledContent("Calorie Goal", value: "\(profile.calculatedCalorieGoal) kcal")
                    LabeledContent("Protein Goal", value: "\(profile.calculatedProteinGoalG) g")
                    LabeledContent("Carb Goal", value: "\(profile.calculatedCarbGoalG) g")
                    LabeledContent("Fat Goal", value: "\(profile.calculatedFatGoalG) g")
                } header: {
                    Text("Calculated Automatically")
                } footer: {
                    Text("These are computed instantly from your parameters (Mifflin-St Jeor formula), not by AI, so they stay accurate.")
                }

                Section("Routine Preferences") {
                    Stepper("Days per week: \(prefs.daysPerWeek)", value: $prefs.daysPerWeek, in: 1...7)
                    Picker("Experience", selection: $prefs.experience) {
                        ForEach(RoutinePreferences.Experience.allCases) { e in Text(e.label).tag(e) }
                    }
                    Picker("Equipment", selection: $prefs.equipment) {
                        ForEach(RoutinePreferences.Equipment.allCases) { e in Text(e.label).tag(e) }
                    }
                    TextField("Focus (e.g. \"upper body strength, some cardio\")", text: $prefs.focus, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section {
                    Button {
                        Task { await generate() }
                    } label: {
                        if isGenerating {
                            HStack { ProgressView(); Text("Generating…") }
                        } else {
                            Label("Generate My Plan with AI", systemImage: "sparkles")
                        }
                    }
                    .disabled(isGenerating)

                    Button("Apply Goals Only (No AI)") {
                        applyGoals()
                    }
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage).foregroundStyle(.red).font(.footnote)
                    }
                }

                if let generatedPlan {
                    Section("Preview: Generated Routine") {
                        ForEach(generatedPlan) { day in
                            if day.isRestDay {
                                LabeledContent(day.dayName, value: "Rest")
                            } else {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(day.dayName).font(.subheadline.weight(.semibold))
                                    ForEach(day.exercises) { ex in
                                        Text("• \(ex.name) — \(ex.setsLabel)\(ex.targetLabel.isEmpty ? "" : ", \(ex.targetLabel)")")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                        Button("Apply This Plan") {
                            applyGoals()
                            workoutStore.replaceWeek(generatedPlan)
                            self.generatedPlan = nil
                        }
                        .fontWeight(.semibold)
                        Button("Discard", role: .destructive) {
                            self.generatedPlan = nil
                        }
                    }
                }
            }
            .navigationTitle("AI Coach")
            .onAppear(perform: loadFromProfile)
        }
    }

    private func loadFromProfile() {
        guard let saved = nutrition.profile else { return }
        weightKg = saved.weightKg
        targetWeightKg = saved.targetWeightKg
        heightCm = saved.heightCm
        age = saved.age
        sex = saved.sex
        activityLevel = saved.activityLevel
    }

    private func applyGoals() {
        nutrition.profile = profile
        nutrition.applyCalculatedGoals()
    }

    private func generate() async {
        isGenerating = true
        errorMessage = nil
        defer { isGenerating = false }

        let system = """
        You are a certified strength & conditioning coach embedded in a workout app. \
        Generate a 7-day weekly workout routine as raw JSON only (no markdown, no commentary), \
        matching exactly this schema: {"days":[{"dayIndex":0-6 (0=Sunday,6=Saturday),"dayName":string,\
        "exercises":[{"name":string,"mode":"manualReps"|"timedHold"|"freeTimer"|"restDay","sets":int,\
        "target":int (reps for manualReps, seconds for timedHold, 0 otherwise),"info":string (one short \
        how-to sentence)}]}]}. Rest days should have an empty exercises array. Give exactly the requested \
        number of training days spread sensibly across the week, and make the rest of the days rest days.

        Naming rule for "dayName": always prefix it with the full weekday name, then a split label \
        describing what that day trains, e.g. "Monday – Push", "Tuesday – Pull", \
        "Wednesday – Legs", "Thursday – Upper Body", "Friday – Lower Body", \
        "Saturday – Full Body", "Sunday – Rest".
        """

        let prompt = """
        Generate a routine for: \(prefs.daysPerWeek) training days per week, \
        \(prefs.experience.label) experience, equipment available: \(prefs.equipment.label). \
        Goal: \(derivedGoal.label). Focus/preferences: \(prefs.focus). \
        Current stats: \(Int(weightKg))kg (target: \(Int(targetWeightKg))kg), \
        \(Int(heightCm))cm, age \(age), \(sex.label). \
        Every dayName must be "<Weekday> – <Split>", e.g. "Monday – Pull".
        """

        do {
            let text = try await AIService.generate(
                systemInstruction: system,
                history: [.init(role: "user", text: prompt)],
                jsonMode: true
            )
            guard let data = text.data(using: .utf8) else { throw GroqError.badResponse }
            let plan = try JSONDecoder().decode(AIWorkoutPlan.self, from: data)
            generatedPlan = plan.toDayPlans()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
