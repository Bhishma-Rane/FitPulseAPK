//
//  AIService.swift
//  FitPulse
//
//  Unified AI routing layer. All calls from Chat, AICoach, and nutrition
//  scanning go through here. Groq is the primary provider; Gemini is the
//  automatic fallback for text, and always the provider for vision (image)
//  calls since Groq's standard plan is text-only.
//

import Foundation

enum AIService {

    typealias Turn = GroqService.Turn

    // MARK: - Text generation

    /// Sends a conversation and returns the model's reply.
    /// Tries Groq first; falls back to Gemini if Groq throws.
    static func generate(
        systemInstruction: String,
        history: [Turn],
        jsonMode: Bool = false
    ) async throws -> String {
        // 1. Try Groq (primary)
        do {
            return try await GroqService.generate(
                systemInstruction: systemInstruction,
                history: history,
                jsonMode: jsonMode
            )
        } catch {
            print("⚠️ Groq failed (\(error.localizedDescription)) — falling back to Gemini")
        }

        // 2. Fall back to Gemini
        let geminiHistory = history.map { GeminiService.Turn(role: $0.role, text: $0.text) }
        return try await GeminiService.generate(
            systemInstruction: systemInstruction,
            history: geminiHistory,
            jsonMode: jsonMode
        )
    }

    // MARK: - Vision (image + text)

    /// Sends an image + text prompt. Always routed to Gemini (Groq is
    /// text-only on the standard plan).
    static func generateWithImage(
        systemInstruction: String,
        prompt: String,
        imageData: Data,
        mimeType: String,
        jsonMode: Bool = false
    ) async throws -> String {
        try await GeminiService.generateWithImage(
            systemInstruction: systemInstruction,
            prompt: prompt,
            imageData: imageData,
            mimeType: mimeType,
            jsonMode: jsonMode
        )
    }
}
