//
//  GroqService.swift
//  FitPulse
//
//  Groq inference API client (OpenAI-compatible). Primary AI provider for
//  Coach Chat and routine generation. Falls back to GeminiService on error.
//  Uses llama-3.3-70b-versatile for high-quality, fast responses.
//
//  API docs: https://console.groq.com/docs/openai
//

import Foundation

enum GroqError: LocalizedError {
    case missingAPIKey
    case badResponse
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Add your Groq API key in Config/Secrets.swift to use AI features."
        case .badResponse:
            return "Groq returned an unexpected response."
        case .http(let code, let message):
            return "Groq request failed (\(code)): \(message)"
        }
    }
}

enum GroqService {

    private static let model = "llama-3.3-70b-versatile"
    private static let baseURL = "https://api.groq.com/openai/v1/chat/completions"

    /// A single turn in the conversation. Role: "system", "user", or "assistant".
    struct Turn {
        var role: String
        var text: String
    }

    /// Sends a multi-turn conversation and returns the model's reply.
    /// - Parameters:
    ///   - systemInstruction: Persistent context / persona sent as the system message.
    ///   - history: Prior turns (user & assistant), oldest first.
    ///   - jsonMode: If true, instructs the model to reply with raw JSON only.
    static func generate(
        systemInstruction: String,
        history: [Turn],
        jsonMode: Bool = false
    ) async throws -> String {
        guard Secrets.groqAPIKey != "YOUR_GROQ_API_KEY", !Secrets.groqAPIKey.isEmpty else {
            throw GroqError.missingAPIKey
        }

        var messages: [[String: String]] = [["role": "system", "content": systemInstruction]]
        for turn in history {
            // Groq uses "assistant" instead of "model" (OpenAI convention)
            let role = turn.role == "model" ? "assistant" : turn.role
            messages.append(["role": role, "content": turn.text])
        }

        var body: [String: Any] = [
            "model": model,
            "messages": messages,
            "max_tokens": 1024,
            "temperature": 0.7
        ]
        if jsonMode {
            body["response_format"] = ["type": "json_object"]
        }

        guard let url = URL(string: baseURL) else { throw GroqError.badResponse }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(Secrets.groqAPIKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else { throw GroqError.badResponse }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "unknown error"
            throw GroqError.http(http.statusCode, message)
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let choices = json["choices"] as? [[String: Any]],
            let message = choices.first?["message"] as? [String: Any],
            let text = message["content"] as? String
        else {
            throw GroqError.badResponse
        }

        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Vision-capable image + text request (falls back to text-only on Groq
    /// since the standard Groq plan is text-only; Gemini handles image analysis).
    /// This exists so callers can use a unified interface.
    static func generateWithImage(
        systemInstruction: String,
        prompt: String,
        imageData: Data,
        mimeType: String,
        jsonMode: Bool = false
    ) async throws -> String {
        // Groq's standard plan is text-only — delegate to Gemini for vision
        throw GroqError.badResponse
    }
}
