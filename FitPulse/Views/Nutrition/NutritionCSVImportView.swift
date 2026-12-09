//
//  NutritionCSVImportView.swift
//  WorkoutTracker
//
//  Lets the user pick a .csv file (e.g. one exported earlier from Settings
//  > Export, or a food log exported from a spreadsheet) and log every row
//  into the nutrition diary. Understands the app's own export header
//  (date,meal,food,serving,calories,protein_g,carbs_g,fat_g,custom) and is
//  lenient about column order / capitalization / a few common date formats
//  so a hand-built spreadsheet works too.
//

import SwiftUI
import UniformTypeIdentifiers

struct NutritionCSVImportView: View {
    @Environment(NutritionStore.self) private var nutrition
    @Environment(HealthKitManager.self) private var healthKit
    @Environment(\.dismiss) private var dismiss

    @State private var showFilePicker = false
    @State private var isImporting = false
    @State private var result: ImportResult?
    @State private var errorMessage: String?

    private struct ImportResult {
        var imported: Int
        var skipped: Int
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                Image(systemName: "square.and.arrow.down.on.square")
                    .font(.system(size: 44))
                    .foregroundStyle(Color.accentColor)

                Text("Import Food Log from CSV")
                    .font(.headline)

                Text("Pick a CSV file with columns for date, meal, food, calories, protein, carbs, and fat. Works with files exported from this app's Settings > Export, or your own spreadsheet.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                if isImporting {
                    ProgressView("Importing…")
                } else if let result {
                    VStack(spacing: 4) {
                        Label("\(result.imported) entries imported", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        if result.skipped > 0 {
                            Text("\(result.skipped) row\(result.skipped == 1 ? "" : "s") skipped (couldn't be read)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                if let errorMessage {
                    Text(errorMessage).font(.footnote).foregroundStyle(.red)
                }

                Button {
                    showFilePicker = true
                } label: {
                    Label(result == nil ? "Choose CSV File" : "Import Another File", systemImage: "doc.badge.plus")
                }
                .buttonStyle(.borderedProminent)
                .disabled(isImporting)
            }
            .padding()
            .navigationTitle("Import CSV")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Done") { dismiss() }
                }
            }
            .fileImporter(isPresented: $showFilePicker, allowedContentTypes: [.commaSeparatedText, .plainText]) { pickerResult in
                switch pickerResult {
                case .success(let url):
                    Task { await importFile(at: url) }
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
        }
        .presentationDetents([.medium])
    }

    @MainActor
    private func importFile(at url: URL) async {
        isImporting = true
        errorMessage = nil
        defer { isImporting = false }

        // Security-scoped access is required for files picked from outside
        // the app's own sandbox (iCloud Drive, Files app, etc).
        let didStartAccess = url.startAccessingSecurityScopedResource()
        defer { if didStartAccess { url.stopAccessingSecurityScopedResource() } }

        do {
            let text = try String(contentsOf: url, encoding: .utf8)
            let (entries, skipped) = CSVFoodParser.parse(text)
            for entry in entries {
                nutrition.add(entry)
                await healthKit.saveNutrition(entry)
            }
            result = ImportResult(imported: entries.count, skipped: skipped)
        } catch {
            errorMessage = "Couldn't read that file: \(error.localizedDescription)"
        }
    }
}

/// Parses a CSV into `FoodLogEntry` values. Header-driven so column order
/// doesn't matter, and case-insensitive so "Calories" and "calories" both work.
enum CSVFoodParser {

    static func parse(_ text: String) -> (entries: [FoodLogEntry], skipped: Int) {
        var lines = text.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !lines.isEmpty else { return ([], 0) }

        let header = splitCSVLine(lines.removeFirst()).map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func index(_ names: [String]) -> Int? {
            for name in names {
                if let i = header.firstIndex(of: name) { return i }
            }
            return nil
        }

        let dateIdx = index(["date", "timestamp", "logged_at"])
        let mealIdx = index(["meal", "meal_type", "mealtype"])
        let foodIdx = index(["food", "name", "description", "item"])
        let servingIdx = index(["serving", "serving_description", "portion"])
        let calIdx = index(["calories", "calorie", "kcal"])
        let proteinIdx = index(["protein_g", "protein"])
        let carbIdx = index(["carbs_g", "carbs", "carbohydrates"])
        let fatIdx = index(["fat_g", "fat"])

        guard foodIdx != nil, calIdx != nil else {
            // Can't make sense of this file at all — no recognizable food/calorie columns.
            return ([], lines.count)
        }

        var entries: [FoodLogEntry] = []
        var skipped = 0

        for line in lines {
            let fields = splitCSVLine(line)
            guard let foodIdx, let calIdx,
                  foodIdx < fields.count, calIdx < fields.count,
                  !fields[foodIdx].isEmpty,
                  let calories = Double(fields[calIdx]) else {
                skipped += 1
                continue
            }

            let date = dateIdx.flatMap { $0 < fields.count ? parseDate(fields[$0]) : nil } ?? Date()
            let mealRaw = mealIdx.flatMap { $0 < fields.count ? fields[$0].lowercased() : nil }
            let meal = MealType.allCases.first { $0.rawValue == mealRaw } ?? MealType(fromLabel: mealRaw) ?? .snack
            let serving = servingIdx.flatMap { $0 < fields.count ? fields[$0] : nil }
            let protein = proteinIdx.flatMap { $0 < fields.count ? Double(fields[$0]) : nil } ?? 0
            let carbs = carbIdx.flatMap { $0 < fields.count ? Double(fields[$0]) : nil } ?? 0
            let fat = fatIdx.flatMap { $0 < fields.count ? Double(fields[$0]) : nil } ?? 0

            entries.append(FoodLogEntry(
                date: date,
                mealType: meal,
                description: fields[foodIdx],
                servingDescription: (serving?.isEmpty == false) ? serving! : "Imported entry",
                macros: FoodMacros(calories: calories, proteinG: protein, carbsG: carbs, fatG: fat),
                isCustom: true
            ))
        }

        return (entries, skipped)
    }

    /// Splits one CSV line on commas, respecting double-quoted fields that
    /// may themselves contain commas (standard CSV quoting).
    private static func splitCSVLine(_ line: String) -> [String] {
        var fields: [String] = []
        var current = ""
        var inQuotes = false
        for char in line {
            if char == "\"" {
                inQuotes.toggle()
            } else if char == "," && !inQuotes {
                fields.append(current.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")))
                current = ""
            } else {
                current.append(char)
            }
        }
        fields.append(current.trimmingCharacters(in: CharacterSet(charactersIn: "\" ")))
        return fields
    }

    private static func parseDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        if let date = ISO8601DateFormatter().date(from: trimmed) { return date }

        for format in ["yyyy-MM-dd'T'HH:mm:ss", "yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd", "MM/dd/yyyy", "dd/MM/yyyy"] {
            let formatter = DateFormatter()
            formatter.dateFormat = format
            formatter.locale = Locale(identifier: "en_US_POSIX")
            if let date = formatter.date(from: trimmed) { return date }
        }
        return nil
    }
}

private extension MealType {
    /// Matches a human-typed label like "Breakfast" or "snacks" back to the case.
    init?(fromLabel raw: String?) {
        guard let raw else { return nil }
        let match = MealType.allCases.first { $0.label.lowercased() == raw || $0.label.lowercased().dropLast() == raw }
        guard let match else { return nil }
        self = match
    }
}
