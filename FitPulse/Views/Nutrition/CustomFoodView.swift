//
//  CustomFoodView.swift
//  WorkoutTracker
//
//  Lets the user add a food that isn't in USDA FoodData Central (a home
//  recipe, a restaurant meal, etc.) by typing in its macros directly.
//

import SwiftUI
import PhotosUI
import UIKit

struct CustomFoodView: View {
    let logDate: Date
    var initialMealType: MealType = .snack

    @Environment(NutritionStore.self) private var nutrition
    @Environment(HealthKitManager.self) private var healthKit
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var mealType: MealType
    @State private var calories = ""
    @State private var protein = ""
    @State private var carbs = ""
    @State private var fat = ""

    // AI quick-fill: snap/pick a meal photo, or describe it in words, and
    // let Gemini estimate the macros above instead of typing them by hand.
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var showCamera = false
    @State private var mealDescription = ""
    @State private var isAnalyzing = false
    @State private var analysisError: String?
    @State private var lastFilledByAI = false
    @State private var aiServingDescription: String?

    private var cameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera) && CameraCaptureView.isConfigured
    }

    init(logDate: Date, initialMealType: MealType = .snack) {
        self.logDate = logDate
        self.initialMealType = initialMealType
        _mealType = State(initialValue: initialMealType)
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && Double(calories) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack(spacing: 12) {
                        if cameraAvailable {
                            Button {
                                showCamera = true
                            } label: {
                                Label("Snap Photo", systemImage: "camera.fill")
                            }
                            .buttonStyle(.bordered)
                        }
                        PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                            Label("Choose Photo", systemImage: "photo")
                        }
                        .buttonStyle(.bordered)
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) && !CameraCaptureView.isConfigured {
                        Text("Camera capture isn't set up yet in Xcode — add NSCameraUsageDescription to the target's Info settings (see SETUP.md), then rebuild. \"Choose Photo\" works in the meantime.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    HStack {
                        TextField("Or describe it: \"two eggs and toast\"", text: $mealDescription, axis: .vertical)
                            .lineLimit(1...3)
                        Button {
                            Task { await analyzeDescription() }
                        } label: {
                            Image(systemName: "sparkles")
                        }
                        .disabled(mealDescription.trimmingCharacters(in: .whitespaces).isEmpty || isAnalyzing)
                    }

                    if isAnalyzing {
                        HStack { ProgressView(); Text("Estimating nutrition\u{2026}").foregroundStyle(.secondary) }
                    }
                    if let analysisError {
                        Text(analysisError).font(.caption).foregroundStyle(.red)
                    }
                    if lastFilledByAI && !isAnalyzing {
                        Label("Filled by AI \u{2014} review before saving", systemImage: "checkmark.circle")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Quick Fill with AI")
                } footer: {
                    Text("Gemini estimates calories and macros from a photo or description. Always an estimate \u{2014} double-check before adding.")
                }

                Section("Food") {
                    TextField("Name", text: $name)
                    Picker("Meal", selection: $mealType) {
                        ForEach(MealType.allCases.sorted { $0.sortOrder < $1.sortOrder }) { meal in
                            Label(meal.label, systemImage: meal.systemImage).tag(meal)
                        }
                    }
                }

                Section("Nutrition") {
                    LabeledContent("Calories") {
                        TextField("kcal", text: $calories)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Protein") {
                        TextField("g", text: $protein)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Carbs") {
                        TextField("g", text: $carbs)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                    LabeledContent("Fat") {
                        TextField("g", text: $fat)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                    }
                }
            }
            .navigationTitle("Custom Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") { save() }
                        .fontWeight(.semibold)
                        .disabled(!isValid)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $showCamera) {
            CameraCaptureView { data in
                Task { await analyzePhoto(data) }
            }
            .ignoresSafeArea()
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            Task {
                guard let newItem, let data = try? await newItem.loadTransferable(type: Data.self) else { return }
                await analyzePhoto(data)
            }
        }
    }

    // MARK: - AI quick-fill

    @MainActor
    private func analyzePhoto(_ data: Data) async {
        isAnalyzing = true
        analysisError = nil
        defer { isAnalyzing = false }
        do {
            let estimate = try await MealVisionService.analyzeMealPhoto(imageData: data)
            apply(estimate)
        } catch {
            analysisError = error.localizedDescription
        }
    }

    @MainActor
    private func analyzeDescription() async {
        let description = mealDescription.trimmingCharacters(in: .whitespaces)
        guard !description.isEmpty else { return }
        isAnalyzing = true
        analysisError = nil
        defer { isAnalyzing = false }
        do {
            let estimate = try await MealVisionService.analyzeMealDescription(description)
            apply(estimate)
        } catch {
            analysisError = error.localizedDescription
        }
    }

    private func apply(_ estimate: MealEstimate) {
        name = estimate.name
        calories = String(Int(estimate.calories.rounded()))
        protein = String(Int(estimate.proteinG.rounded()))
        carbs = String(Int(estimate.carbsG.rounded()))
        fat = String(Int(estimate.fatG.rounded()))
        aiServingDescription = estimate.servingDescription
        lastFilledByAI = true
    }

    private func save() {
        let entry = nutrition.addCustomFood(
            name: name.trimmingCharacters(in: .whitespaces),
            mealType: mealType,
            date: logDate,
            calories: Double(calories) ?? 0,
            proteinG: Double(protein) ?? 0,
            carbsG: Double(carbs) ?? 0,
            fatG: Double(fat) ?? 0,
            servingDescription: lastFilledByAI ? aiServingDescription : nil
        )
        Task { await healthKit.saveNutrition(entry) }
        dismiss()
    }
}
