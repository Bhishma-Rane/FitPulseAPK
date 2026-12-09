//
//  FoodModels.swift
//  WorkoutTracker
//
//  Local models for the nutrition tab. `FoodSearchResult` is the app's own,
//  simplified shape decoded out of the raw USDA response in NutritionAPIService.
//

import Foundation

struct FoodMacros: Codable, Hashable {
    var calories: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double

    static let zero = FoodMacros(calories: 0, proteinG: 0, carbsG: 0, fatG: 0)

    static func + (lhs: FoodMacros, rhs: FoodMacros) -> FoodMacros {
        FoodMacros(
            calories: lhs.calories + rhs.calories,
            proteinG: lhs.proteinG + rhs.proteinG,
            carbsG: lhs.carbsG + rhs.carbsG,
            fatG: lhs.fatG + rhs.fatG
        )
    }
}

/// Which meal a logged food belongs to.
enum MealType: String, Codable, CaseIterable, Identifiable {
    case breakfast
    case lunch
    case dinner
    case snack

    var id: String { rawValue }

    var label: String {
        switch self {
        case .breakfast: "Breakfast"
        case .lunch: "Lunch"
        case .dinner: "Dinner"
        case .snack: "Snacks"
        }
    }

    var systemImage: String {
        switch self {
        case .breakfast: "sunrise.fill"
        case .lunch: "sun.max.fill"
        case .dinner: "moon.stars.fill"
        case .snack: "leaf.fill"
        }
    }

    /// Display order (breakfast -> lunch -> dinner -> snacks), independent of enum declaration order.
    var sortOrder: Int {
        switch self {
        case .breakfast: 0
        case .lunch: 1
        case .dinner: 2
        case .snack: 3
        }
    }
}

struct FoodSearchResult: Identifiable, Hashable {
    var id: Int // fdcId
    var description: String
    var brandName: String?
    /// Macros as reported by USDA, generally per 100g unless the item is branded
    /// with its own serving size (handled at add-to-log time via the multiplier).
    var macros: FoodMacros
    var servingDescription: String
}

struct FoodLogEntry: Identifiable, Codable, Hashable {
    var id: UUID
    var date: Date
    var mealType: MealType
    var description: String
    var servingDescription: String
    var macros: FoodMacros
    /// True for foods the user typed in themselves rather than pulled from USDA.
    var isCustom: Bool

    init(
        id: UUID = UUID(),
        date: Date,
        mealType: MealType = .snack,
        description: String,
        servingDescription: String,
        macros: FoodMacros,
        isCustom: Bool = false
    ) {
        self.id = id
        self.date = date
        self.mealType = mealType
        self.description = description
        self.servingDescription = servingDescription
        self.macros = macros
        self.isCustom = isCustom
    }

    enum CodingKeys: String, CodingKey {
        case id, date, mealType, description, servingDescription, macros, isCustom
    }

    // Custom decoding so older saved logs (from before meal types / custom
    // foods existed) still load instead of silently disappearing.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        date = try c.decode(Date.self, forKey: .date)
        mealType = try c.decodeIfPresent(MealType.self, forKey: .mealType) ?? .snack
        description = try c.decode(String.self, forKey: .description)
        servingDescription = try c.decode(String.self, forKey: .servingDescription)
        macros = try c.decode(FoodMacros.self, forKey: .macros)
        isCustom = try c.decodeIfPresent(Bool.self, forKey: .isCustom) ?? false
    }
}
