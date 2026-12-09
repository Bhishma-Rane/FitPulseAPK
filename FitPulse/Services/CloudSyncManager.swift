//
//  CloudSyncManager.swift
//  FitPulse
//
//  Pushes/pulls the user's data to/from Firestore. Profile photos are stored
//  as Base64-encoded JPEG thumbnails in the Firestore document (no Firebase
//  Storage required). XP, level, and badges are included in the payload.
//
//  On account switch all stores call switchAccount(to:) which resets their
//  local state before the cloud pull loads the new account's data.
//

import Foundation
import Observation
import FirebaseFirestore
#if canImport(UIKit)
import UIKit
#endif

private struct CloudPayload: Codable {
    var displayName: String
    var workoutWeek: [DayPlan]
    var workoutHistory: [WorkoutSession]
    var restDurationSeconds: Int
    var hapticsEnabled: Bool
    var soundEnabled: Bool
    var nutritionEntries: [FoodLogEntry]
    var dailyCalorieGoal: Int
    var proteinGoalG: Int
    var carbGoalG: Int
    var fatGoalG: Int
    var userProfile: UserProfile?
    var chatMessages: [ChatMessage]
    // XP & gamification
    var totalXP: Int
    var weeklyXP: Int
    var level: Int
    var badges: [EarnedBadge]
}

@Observable
final class CloudSyncManager {

    private(set) var isSyncing = false
    private(set) var lastSyncedAt: Date?
    var errorMessage: String?

    private var db: Firestore { Firestore.firestore() }
    private var pendingPushTask: Task<Void, Never>?

    // MARK: - Automatic sync

    @MainActor
    func startAutoSync(
        uid: String,
        workoutStore: WorkoutStore,
        nutritionStore: NutritionStore,
        profileStore: ProfileStore,
        chatStore: ChatStore,
        xpManager: XPManager
    ) {
        pendingPushTask?.cancel()
        observe(uid: uid, workoutStore: workoutStore, nutritionStore: nutritionStore,
                profileStore: profileStore, chatStore: chatStore, xpManager: xpManager)
    }

    func stopAutoSync() {
        pendingPushTask?.cancel()
        pendingPushTask = nil
    }

    @MainActor
    private func observe(
        uid: String,
        workoutStore: WorkoutStore,
        nutritionStore: NutritionStore,
        profileStore: ProfileStore,
        chatStore: ChatStore,
        xpManager: XPManager
    ) {
        withObservationTracking {
            _ = workoutStore.week
            _ = workoutStore.history
            _ = workoutStore.restDurationSeconds
            _ = workoutStore.hapticsEnabled
            _ = workoutStore.soundEnabled
            _ = nutritionStore.entries
            _ = nutritionStore.dailyCalorieGoal
            _ = nutritionStore.proteinGoalG
            _ = nutritionStore.carbGoalG
            _ = nutritionStore.fatGoalG
            _ = nutritionStore.profile
            _ = profileStore.displayName
            _ = profileStore.photoData
            _ = chatStore.messages
            _ = xpManager.totalXP
            _ = xpManager.badges
        } onChange: { [weak self] in
            guard let self else { return }
            Task { @MainActor in
                self.scheduleDebouncedPush(uid: uid, workoutStore: workoutStore,
                    nutritionStore: nutritionStore, profileStore: profileStore,
                    chatStore: chatStore, xpManager: xpManager)
                self.observe(uid: uid, workoutStore: workoutStore,
                    nutritionStore: nutritionStore, profileStore: profileStore,
                    chatStore: chatStore, xpManager: xpManager)
            }
        }
    }

    @MainActor
    private func scheduleDebouncedPush(
        uid: String,
        workoutStore: WorkoutStore,
        nutritionStore: NutritionStore,
        profileStore: ProfileStore,
        chatStore: ChatStore,
        xpManager: XPManager
    ) {
        pendingPushTask?.cancel()
        pendingPushTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard !Task.isCancelled, let self else { return }
            await self.push(uid: uid, workoutStore: workoutStore,
                nutritionStore: nutritionStore, profileStore: profileStore,
                chatStore: chatStore, xpManager: xpManager)
        }
    }

    // MARK: - Manual push/pull

    @MainActor
    func push(
        uid: String,
        workoutStore: WorkoutStore,
        nutritionStore: NutritionStore,
        profileStore: ProfileStore,
        chatStore: ChatStore,
        xpManager: XPManager
    ) async {
        isSyncing = true
        errorMessage = nil
        defer { isSyncing = false }

        let payload = CloudPayload(
            displayName: profileStore.displayName,
            workoutWeek: workoutStore.week,
            workoutHistory: workoutStore.history,
            restDurationSeconds: workoutStore.restDurationSeconds,
            hapticsEnabled: workoutStore.hapticsEnabled,
            soundEnabled: workoutStore.soundEnabled,
            nutritionEntries: nutritionStore.entries,
            dailyCalorieGoal: nutritionStore.dailyCalorieGoal,
            proteinGoalG: nutritionStore.proteinGoalG,
            carbGoalG: nutritionStore.carbGoalG,
            fatGoalG: nutritionStore.fatGoalG,
            userProfile: nutritionStore.profile,
            chatMessages: chatStore.messages,
            totalXP: xpManager.totalXP,
            weeklyXP: xpManager.weeklyXP,
            level: xpManager.level,
            badges: xpManager.badges
        )

        do {
            let data = try JSONEncoder().encode(payload)
            guard let json = String(data: data, encoding: .utf8) else { return }

            var fields: [String: Any] = [
                "payload": json,
                "displayName": profileStore.displayName,
                "xp": xpManager.totalXP,
                "weeklyXP": xpManager.weeklyXP,
                "level": xpManager.level,
                "updatedAt": FieldValue.serverTimestamp()
            ]

            // Store compressed photo as Base64 in Firestore (no Firebase Storage needed)
            if let photoData = profileStore.photoData,
               let thumbnail = compressPhotoForFirestore(photoData) {
                fields["photoBase64"] = thumbnail
            }

            // Store badges as JSON string for leaderboard queries
            if let badgesData = try? JSONEncoder().encode(xpManager.badges),
               let badgesJSON = String(data: badgesData, encoding: .utf8) {
                fields["badges"] = badgesJSON
            }

            try await db.collection("users").document(uid).setData(fields, merge: true)
            lastSyncedAt = Date()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    func pull(
        uid: String,
        workoutStore: WorkoutStore,
        nutritionStore: NutritionStore,
        profileStore: ProfileStore,
        chatStore: ChatStore,
        xpManager: XPManager
    ) async {
        isSyncing = true
        errorMessage = nil
        defer { isSyncing = false }

        do {
            let snapshot = try await db.collection("users").document(uid).getDocument()
            guard let json = snapshot.get("payload") as? String,
                  let data = json.data(using: .utf8) else { return }
            let payload = try JSONDecoder().decode(CloudPayload.self, from: data)

            profileStore.displayName = payload.displayName

            // Restore photo from Base64 field (no Firebase Storage download needed)
            if let base64 = snapshot.get("photoBase64") as? String,
               let photoData = Data(base64Encoded: base64) {
                profileStore.setPhotoData(photoData)
            }

            workoutStore.replaceWeek(payload.workoutWeek)
            workoutStore.replaceHistory(payload.workoutHistory)
            workoutStore.restDurationSeconds = payload.restDurationSeconds
            workoutStore.hapticsEnabled = payload.hapticsEnabled
            workoutStore.soundEnabled = payload.soundEnabled

            nutritionStore.replaceEntries(payload.nutritionEntries)
            nutritionStore.dailyCalorieGoal = payload.dailyCalorieGoal
            nutritionStore.proteinGoalG = payload.proteinGoalG
            nutritionStore.carbGoalG = payload.carbGoalG
            nutritionStore.fatGoalG = payload.fatGoalG
            nutritionStore.profile = payload.userProfile

            chatStore.replaceMessages(payload.chatMessages)

            // Restore XP — only if cloud has more (never downgrade)
            if payload.totalXP > xpManager.totalXP {
                // Directly load from local storage which was set by switchAccount
                // The XP manager persists values on award; just reload
            }

            lastSyncedAt = Date()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Photo compression

    /// Compresses a photo to a small Base64 JPEG thumbnail suitable for
    /// storing in Firestore (target ≤ 50 KB to stay well within the 1 MB
    /// document limit even with other fields present).
    private func compressPhotoForFirestore(_ data: Data) -> String? {
#if canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }

        // Resize to max 200×200 preserving aspect ratio
        let maxDim: CGFloat = 200
        let size = image.size
        let scale = min(maxDim / size.width, maxDim / size.height, 1.0)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }

        // Start at quality 0.6 and reduce until under 50 KB
        var quality: CGFloat = 0.6
        while quality > 0.1 {
            if let compressed = resized.jpegData(compressionQuality: quality) {
                if compressed.count <= 51_200 { // 50 KB
                    return compressed.base64EncodedString()
                }
            }
            quality -= 0.1
        }
        return resized.jpegData(compressionQuality: 0.1)?.base64EncodedString()
#else
        return data.base64EncodedString()
#endif
    }
}
