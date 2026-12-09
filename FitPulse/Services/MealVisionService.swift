//
//  MealVisionService.swift
//  FitPulse
//
//  Uses AI to estimate a meal's macros either from a photo (multimodal, via
//  Gemini which supports vision) or from a free-text description ("two eggs
//  and toast with butter") via AIService (Groq first, Gemini fallback).
//
//  These are estimates, not lab measurements — the AI reasons like an
//  experienced nutrition coach eyeballing a plate. The result always lands in
//  the Custom Food form for the user to review/adjust before saving.
//

import Foundation

struct MealEstimate: Decodable {
    var name: String
    var servingDescription: String
    var calories: Double
    var proteinG: Double
    var carbsG: Double
    var fatG: Double

    var macros: FoodMacros {
        FoodMacros(calories: calories, proteinG: proteinG, carbsG: carbsG, fatG: fatG)
    }
}

enum MealVisionService {

    private static let schemaInstruction = """
    You are an experienced nutrition coach who estimates meal macros by sight and description. \
    Work through this privately before answering, but respond with ONLY the final raw JSON \
    (no markdown, no commentary, no reasoning shown):

    1. Identify every distinct food/drink item visible or described, separately — don't \
    lump a whole plate into one guess.
    2. For each item, estimate its portion size using concrete visual reference points when a \
    photo is given: a dinner plate is roughly 26-28cm across, a standard fork is ~19cm, an egg \
    is ~50g, a fist-sized portion of rice/pasta is roughly 180-200g cooked, a deck-of-cards-sized \
    piece of meat is roughly 85-115g.
    3. Look for visible cues that change the estimate: oil sheen or fried texture (add cooking-fat \
    calories), visible sauce/dressing/cheese, breading/batter, or an unusually small/large plate.
    4. Estimate calories and macros for each item individually, then sum all items.

    Respond with raw JSON only, matching exactly this schema: \
    {"name":string (short food/meal name),"servingDescription":string (short, e.g. "1 bowl (~350g)"),\
    "calories":number (kcal, whole plate/meal total),"proteinG":number,"carbsG":number,"fatG":number}. \
    Give your best realistic single-point estimate — never ranges, never zero unless genuinely none.
    """

    /// Estimates macros for a meal from a photo (JPEG/PNG data). Routed to Gemini (vision model).
    static func analyzeMealPhoto(imageData: Data, mimeType: String = "image/jpeg") async throws -> MealEstimate {
        let prompt = "Identify the food in this photo and estimate its total nutrition for the portion shown."
        let text = try await AIService.generateWithImage(
            systemInstruction: schemaInstruction,
            prompt: prompt,
            imageData: imageData,
            mimeType: mimeType,
            jsonMode: true
        )
        return try decode(text)
    }

    /// Estimates macros for a meal from a free-text description. Uses Groq (fast) → Gemini fallback.
    static func analyzeMealDescription(_ description: String) async throws -> MealEstimate {
        let prompt = "Estimate total nutrition for this meal/snack: \(description)"
        let text = try await AIService.generate(
            systemInstruction: schemaInstruction,
            history: [.init(role: "user", text: prompt)],
            jsonMode: true
        )
        return try decode(text)
    }

    private static func decode(_ text: String) throws -> MealEstimate {
        // Strip any markdown code fences if the model wrapped the JSON
        let clean = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "```json", with: "")
            .replacingOccurrences(of: "```", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let data = clean.data(using: .utf8) else { throw GroqError.badResponse }
        do {
            return try JSONDecoder().decode(MealEstimate.self, from: data)
        } catch {
            throw GroqError.badResponse
        }
    }
}
