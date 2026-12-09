//
//  UserProfile.swift
//  WorkoutTracker
//
//  Body parameters used to automatically calculate calorie / macro goals.
//  Uses the Mifflin-St Jeor equation (the most accurate widely-validated BMR
//  formula for both men and women) scaled by an activity multiplier for TDEE,
//  then split into protein/fat/carb targets. The calorie goal rounds to the
//  nearest 10; protein/carb/fat goals round to the nearest whole gram.
//

import Foundation

enum BiologicalSex: String, Codable, CaseIterable, Identifiable {
    case male
    case female

    var id: String { rawValue }

    var label: String {
        switch self {
        case .male: "Male"
        case .female: "Female"
        }
    }
}

enum ActivityLevel: String, Codable, CaseIterable, Identifiable {
    case sedentary
    case light
    case moderate
    case active
    case veryActive

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sedentary: "Sedentary (little/no exercise)"
        case .light: "Light (1-3 days/week)"
        case .moderate: "Moderate (3-5 days/week)"
        case .active: "Active (6-7 days/week)"
        case .veryActive: "Very Active (hard exercise + physical job)"
        }
    }

    /// Standard activity multiplier applied to BMR to get TDEE.
    var multiplier: Double {
        switch self {
        case .sedentary: 1.2
        case .light: 1.375
        case .moderate: 1.55
        case .active: 1.725
        case .veryActive: 1.9
        }
    }
}

enum WeightGoal: String, Codable, CaseIterable, Identifiable {
    case lose
    case maintain
    case gain

    var id: String { rawValue }

    var label: String {
        switch self {
        case .lose: "Lose Weight"
        case .maintain: "Maintain Weight"
        case .gain: "Gain Weight"
        }
    }

    /// Daily calorie adjustment from TDEE. +/-500 kcal/day is the standard,
    /// sustainable ~0.45kg (1lb)/week rate used by most evidence-based
    /// nutrition guidance; +300 for a lean gain/bulk.
    var calorieAdjustment: Double {
        switch self {
        case .lose: -500
        case .maintain: 0
        case .gain: 300
        }
    }
}

struct UserProfile: Codable, Equatable {
    var weightKg: Double
    var targetWeightKg: Double
    var heightCm: Double
    var age: Int
    var sex: BiologicalSex
    var activityLevel: ActivityLevel
    var goal: WeightGoal
    /// Free-text health notes the user wants the AI coach to know about
    /// (injuries, conditions, dietary restrictions, preferences, etc.).
    var healthNotes: String

    static let defaultProfile = UserProfile(
        weightKg: 70,
        targetWeightKg: 70,
        heightCm: 170,
        age: 30,
        sex: .male,
        activityLevel: .moderate,
        goal: .maintain,
        healthNotes: ""
    )


    /// Basal Metabolic Rate via Mifflin-St Jeor:
    /// Men:   10*kg + 6.25*cm - 5*age + 5
    /// Women: 10*kg + 6.25*cm - 5*age - 161
    var bmr: Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        return sex == .male ? base + 5 : base - 161
    }

    /// Total Daily Energy Expenditure: BMR scaled by activity level.
    var tdee: Double { bmr * activityLevel.multiplier }

    /// Rounds to the nearest multiple of 10. Used only for the calorie goal.
    static func roundToTen(_ value: Double) -> Int {
        Int((value / 10).rounded()) * 10
    }

    /// Rounds to the nearest whole gram. Protein/carb/fat goals use this —
    /// rounding those to the nearest 10 was overly coarse (e.g. hiding the
    /// difference between a 154g and a 161g protein target).
    static func roundToOne(_ value: Double) -> Int {
        Int(value.rounded())
    }

    /// Body Mass Index: kg / m^2. Kept to one decimal place — the "round to
    /// the nearest 10" rule applies to calorie/macro goals, not BMI.
    var bmi: Double {
        let heightM = heightCm / 100
        guard heightM > 0 else { return 0 }
        return weightKg / (heightM * heightM)
    }

    var bmiCategory: String {
        switch bmi {
        case ..<18.5: "Underweight"
        case 18.5..<25: "Normal weight"
        case 25..<30: "Overweight"
        default: "Obese"
        }
    }

    var calculatedCalorieGoal: Int {
        let target = max(tdee + goal.calorieAdjustment, 0)
        return Self.roundToTen(target)
    }

    /// 1.8 g of protein per kg of bodyweight — a well-supported target for
    /// people who strength train regularly, comfortably inside the
    /// evidence-based range (1.6-2.2 g/kg).
    var calculatedProteinGoalG: Int {
        Self.roundToOne(weightKg * 1.8)
    }

    /// Fat set to 25% of total calories (within the widely recommended
    /// 20-35% range), converted at 9 kcal/g.
    var calculatedFatGoalG: Int {
        let fatCalories = Double(calculatedCalorieGoal) * 0.25
        return Self.roundToOne(fatCalories / 9)
    }

    /// Carbs fill whatever calories remain after protein and fat, at 4 kcal/g.
    var calculatedCarbGoalG: Int {
        let proteinCalories = Double(calculatedProteinGoalG) * 4
        let fatCalories = Double(calculatedFatGoalG) * 9
        let remaining = max(Double(calculatedCalorieGoal) - proteinCalories - fatCalories, 0)
        return Self.roundToOne(remaining / 4)
    }
}
