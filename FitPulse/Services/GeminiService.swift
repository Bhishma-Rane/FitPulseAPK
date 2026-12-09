//
//  GeminiService.swift
//  FitPulse
//
//  Thin wrapper around Google's Gemini API (generateContent).
//  Used as: (1) the fallback when Groq fails for chat/coach, and (2) the
//  primary provider for meal-photo vision analysis (Groq is text-only).
//
//  For the unified AI routing entry point see AIService.swift.
//

import Foundation

enum GeminiError: LocalizedError {
    case missingAPIKey
    case badResponse
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Gemini API key not configured. Add it in Config/Secrets.swift."
        case .badResponse:
            return "Gemini returned an unexpected response."
        case .http(let code, let message):
            return "Gemini request failed (\(code)): \(message)"
        }
    }
}

enum GeminiService {

    private static let model = "gemini-2.0-flash"

    /// A single free-text turn. `role` is "user" or "model".
    struct Turn {
        var role: String
        var text: String
    }

    /// Sends a single user turn that pairs an image with a text prompt (e.g.
    /// "what's in this meal photo?") and returns the model's reply text.
    /// Used by the meal-photo nutrition scanner.
    static func generateWithImage(
        systemInstruction: String,
        prompt: String,
        imageData: Data,
        mimeType: String,
        jsonMode: Bool = false
    ) async throws -> String {
        guard Secrets.geminiAPIKey != "YOUR_GEMINI_API_KEY", !Secrets.geminiAPIKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(Secrets.geminiAPIKey)")!

        var body: [String: Any] = [
            "systemInstruction": [
                "parts": [["text": systemInstruction]]
            ],
            "contents": [
                [
                    "role": "user",
                    "parts": [
                        ["text": prompt],
                        ["inline_data": [
                            "mime_type": mimeType,
                            "data": imageData.base64EncodedString()
                        ]]
                    ]
                ]
            ]
        ]
        if jsonMode {
            body["generationConfig"] = ["responseMimeType": "application/json"]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else { throw GeminiError.badResponse }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "unknown error"
            throw GeminiError.http(http.statusCode, message)
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = json["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else {
            throw GeminiError.badResponse
        }

        return text
    }

    /// Sends a conversation to Gemini and returns the model's reply text.
    /// Used as fallback when Groq is unavailable.
    static func generate(
        systemInstruction: String,
        history: [Turn],
        jsonMode: Bool = false
    ) async throws -> String {
        guard Secrets.geminiAPIKey != "YOUR_GEMINI_API_KEY", !Secrets.geminiAPIKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent?key=\(Secrets.geminiAPIKey)")!

        var body: [String: Any] = [
            "systemInstruction": [
                "parts": [["text": systemInstruction]]
            ],
            "contents": history.map { turn in
                ["role": turn.role, "parts": [["text": turn.text]]]
            }
        ]
        if jsonMode {
            body["generationConfig"] = ["responseMimeType": "application/json"]
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else { throw GeminiError.badResponse }
        guard (200...299).contains(http.statusCode) else {
            let message = String(data: data, encoding: .utf8) ?? "unknown error"
            throw GeminiError.http(http.statusCode, message)
        }

        guard
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = json["candidates"] as? [[String: Any]],
            let content = candidates.first?["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else {
            throw GeminiError.badResponse
        }

        return text
    }
}
