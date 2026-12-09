//
//  Secrets.swift
//  FitPulse
//
//  API keys and admin credentials. USDA FoodData Central's own public
//  "DEMO_KEY" works out of the box but is rate-limited. Swap in your own
//  free key from https://fdc.nal.usda.gov/api-key-signup.html.
//

import Foundation

enum Secrets {
    static let usdaAPIKey = "8xiaMo2bFBarnZCsvqmNG86NpurThPaNttNiMVHb"

    /// Groq API key — primary AI provider (fast LLM inference).
    /// Get yours at https://console.groq.com/keys
    /// Replace YOUR_GROQ_API_KEY with your actual key.
    static let groqAPIKey = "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"

    /// Google Gemini API key — fallback AI provider for Coach Chat
    /// and primary provider for meal-photo vision analysis.
    /// Get yours at https://aistudio.google.com/apikey
    static let geminiAPIKey = "AQ.Ab8RN6K8R7nWEelaRkR2I812QdsK0IpPv7_xZ3iOnQeVapvmAA"
}
