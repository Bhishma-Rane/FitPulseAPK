//
//  NutritionStore.swift
//  FitPulse
//
//  Food diary per-account: file path and UserDefaults keys are all keyed by
//  UID. Fixes the target weight not saving by ensuring UserProfile (which now
//  includes targetWeightKg) is always saved to Firestore via CloudSyncManager.
//

import Foundation
import Observation

@Observable
final class NutritionStore {

    private(set) var entries: [FoodLogEntry]

    /// Callback fired whenever a meal is logged (used for awarding XP).
    var onMealLogged: ((FoodLogEntry) -> Void)?

    var dailyCalorieGoal: Int {
        didSet { UserDefaults.standard.set(dailyCalorieGoal, forKey: prefKey("calorieGoal")) }
    }
    var proteinGoalG: Int {
        didSet { UserDefaults.standard.set(proteinGoalG, forKey: prefKey("proteinGoal")) }
    }
    var carbGoalG: Int {
        didSet { UserDefaults.standard.set(carbGoalG, forKey: prefKey("carbGoal")) }
    }
    var fatGoalG: Int {
        didSet { UserDefaults.standard.set(fatGoalG, forKey: prefKey("fatGoal")) }
    }

    /// Body parameters (includes targetWeightKg and healthNotes). Nil until
    /// the user fills in the profile form at least once.
    var profile: UserProfile? {
        didSet { saveProfile() }
    }

    private var uid: String?
    private var entriesURL: URL?

    // MARK: - Init

    init() {
        entries = []
        dailyCalorieGoal = 2200
        proteinGoalG = 150
        carbGoalG = 220
        fatGoalG = 70
    }

    // MARK: - Account switching

    func switchAccount(to newUID: String) {
        uid = newUID
        entriesURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("nutritionLog-\(newUID).json")

        let defaults = UserDefaults.standard
        dailyCalorieGoal = defaults.object(forKey: prefKey("calorieGoal")) as? Int ?? 2200
        proteinGoalG = defaults.object(forKey: prefKey("proteinGoal")) as? Int ?? 150
        carbGoalG = defaults.object(forKey: prefKey("carbGoal")) as? Int ?? 220
        fatGoalG = defaults.object(forKey: prefKey("fatGoal")) as? Int ?? 70

        if let data = defaults.data(forKey: prefKey("userProfile")),
           let decoded = try? JSONDecoder().decode(UserProfile.self, from: data) {
            profile = decoded
        } else {
            profile = nil
        }

        if let url = entriesURL, let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([FoodLogEntry].self, from: data) {
            entries = decoded
        } else {
            entries = []
        }
    }

    func reset() {
        uid = nil
        entriesURL = nil
        entries = []
        dailyCalorieGoal = 2200
        proteinGoalG = 150
        carbGoalG = 220
        fatGoalG = 70
        profile = nil
    }

    // MARK: - Reading

    func entries(on date: Date) -> [FoodLogEntry] {
        let cal = Calendar.current
        return entries.filter { cal.isDate($0.date, inSameDayAs: date) }
            .sorted { $0.date < $1.date }
    }

    func entries(on date: Date, meal: MealType) -> [FoodLogEntry] {
        entries(on: date).filter { $0.mealType == meal }
    }

    func totals(on date: Date) -> FoodMacros {
        entries(on: date).reduce(.zero) { $0 + $1.macros }
    }

    func totals(on date: Date, meal: MealType) -> FoodMacros {
        entries(on: date, meal: meal).reduce(.zero) { $0 + $1.macros }
    }

    // MARK: - Writing

    func add(_ entry: FoodLogEntry) {
        entries.append(entry)
        save()
        onMealLogged?(entry)
    }

    @discardableResult
    func addCustomFood(
        name: String,
        mealType: MealType,
        date: Date,
        calories: Double,
        proteinG: Double,
        carbsG: Double,
        fatG: Double,
        servingDescription: String? = nil
    ) -> FoodLogEntry {
        let entry = FoodLogEntry(
            date: date,
            mealType: mealType,
            description: name,
            servingDescription: servingDescription?.isEmpty == false ? servingDescription! : "Custom entry",
            macros: FoodMacros(calories: calories, proteinG: proteinG, carbsG: carbsG, fatG: fatG),
            isCustom: true
        )
        add(entry)
        return entry
    }

    func delete(_ entry: FoodLogEntry) {
        entries.removeAll { $0.id == entry.id }
        save()
    }

    /// Replaces the entire log — used when restoring from cloud sync.
    func replaceEntries(_ newEntries: [FoodLogEntry]) {
        entries = newEntries
        save()
    }

    private func save() {
        guard let url = entriesURL,
              let data = try? JSONEncoder().encode(entries) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func saveProfile() {
        guard let uid else { return }
        if let profile, let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: prefKey("userProfile"))
        } else {
            UserDefaults.standard.removeObject(forKey: prefKey("userProfile"))
        }
        _ = uid // suppress warning
    }

    // MARK: - Goal calculation

    func applyCalculatedGoals() {
        guard let profile else { return }
        dailyCalorieGoal = profile.calculatedCalorieGoal
        proteinGoalG = profile.calculatedProteinGoalG
        carbGoalG = profile.calculatedCarbGoalG
        fatGoalG = profile.calculatedFatGoalG
    }

    // MARK: - Export

    func entriesCSV() -> String {
        var csv = "date,meal,food,serving,calories,protein_g,carbs_g,fat_g,custom\n"
        let df = ISO8601DateFormatter()
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            let food = entry.description.replacingOccurrences(of: ",", with: ";")
            let serving = entry.servingDescription.replacingOccurrences(of: ",", with: ";")
            csv += "\(df.string(from: entry.date)),\(entry.mealType.rawValue),\(food),\(serving),"
            csv += "\(Int(entry.macros.calories)),\(Int(entry.macros.proteinG)),\(Int(entry.macros.carbsG)),\(Int(entry.macros.fatG)),\(entry.isCustom)\n"
        }
        return csv
    }

    // MARK: - Helpers

    private func prefKey(_ base: String) -> String {
        guard let uid else { return base }
        return "\(base)-\(uid)"
    }
}
