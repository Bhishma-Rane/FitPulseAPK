//
//  ChatStore.swift
//  FitPulse
//
//  Backs the Coach Chat tab. Conversation is per-account: the JSON file and
//  all state are keyed by UID, so switching accounts gives each user their
//  own private chat history. Uses AIService (Groq → Gemini fallback).
//
//  The contextSummary now includes rich data: full workout week plan,
//  completed sessions, logged meals, body profile, health notes, and streaks —
//  so the AI coach can give truly personalised, data-grounded advice.
//

import Foundation
import Observation

struct ChatMessage: Identifiable, Codable {
    var id: UUID = UUID()
    var role: String // "user" or "assistant"
    var text: String
    var date: Date = Date()
}

@Observable
final class ChatStore {
    private(set) var messages: [ChatMessage]
    private(set) var isSending = false
    private(set) var errorMessage: String?

    private var uid: String?
    private var fileURL: URL?

    init() {
        messages = []
    }

    // MARK: - Account switching

    func switchAccount(to newUID: String) {
        uid = newUID
        fileURL = chatFileURL(newUID)
        loadMessages()
    }

    func reset() {
        uid = nil
        fileURL = nil
        messages = []
    }

    // MARK: - Loading

    private func loadMessages() {
        guard let url = fileURL else { return }
        if let data = try? Data(contentsOf: url),
           let decoded = try? JSONDecoder().decode([ChatMessage].self, from: data) {
            messages = decoded
        } else {
            messages = []
        }
    }

    // MARK: - Clearing

    func clear() {
        messages.removeAll()
        save()
    }

    /// Replaces the entire conversation — used when restoring from cloud sync.
    func replaceMessages(_ newMessages: [ChatMessage]) {
        messages = newMessages
        save()
    }

    // MARK: - Sending

    /// Sends a user message, appends the AI's reply once it arrives.
    func send(_ text: String, contextSummary: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        messages.append(ChatMessage(role: "user", text: trimmed))
        save()
        isSending = true
        errorMessage = nil
        defer { isSending = false }

        let system = """
        You are FitPulse's friendly, knowledgeable fitness and nutrition coach. Give practical, \
        encouraging, safe advice tailored to this specific user's real data below. Keep answers \
        concise unless the user asks for detail. Never claim to replace a doctor for medical concerns \
        — suggest professional care when relevant. Address the user's specific exercises, meals, and \
        conditions when they're relevant to the question.

        === USER'S CURRENT DATA ===
        \(contextSummary)
        """

        // Groq uses "assistant" for model turns; convert our stored "model" role
        let history = messages.map { msg -> AIService.Turn in
            let role = msg.role == "model" ? "assistant" : msg.role
            return AIService.Turn(role: role, text: msg.text)
        }

        do {
            let reply = try await AIService.generate(systemInstruction: system, history: history)
            messages.append(ChatMessage(role: "assistant", text: reply))
            save()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Persistence

    private func save() {
        guard let url = fileURL,
              let data = try? JSONEncoder().encode(messages) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func chatFileURL(_ uid: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("coachChat-\(uid).json")
    }
}
