//
//  AuthGateView.swift
//  FitPulse
//
//  Root view: shows the first-install onboarding intro once (device-global),
//  then the sign-in flow until the user is authenticated and their email is
//  verified, then the main app. When the account UID changes (new login or
//  account switch), all stores are reset and reloaded for the new account
//  BEFORE the cloud pull, so stale data from a previous account never bleeds
//  through.
//

import SwiftUI

struct AuthGateView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(NutritionStore.self) private var nutritionStore
    @Environment(ProfileStore.self) private var profileStore
    @Environment(ChatStore.self) private var chatStore
    @Environment(CloudSyncManager.self) private var cloudSync
    @Environment(TutorialManager.self) private var tutorial
    @Environment(XPManager.self) private var xpManager
    @Environment(LeaderboardManager.self) private var leaderboard
    @Environment(ReminderManager.self) private var reminderManager
    @Environment(AccountCacheManager.self) private var accountCache

    @State private var hasSeenOnboarding: Bool = UserDefaults.standard.bool(forKey: "hasSeenOnboarding")

    var body: some View {
        Group {
            if !hasSeenOnboarding {
                OnboardingView(onComplete: {
                    UserDefaults.standard.set(true, forKey: "hasSeenOnboarding")
                    hasSeenOnboarding = true
                })
            } else if auth.isLoading {
                ProgressView()
                    .scaleEffect(1.5)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color(.systemBackground))
            } else if !auth.isSignedIn {
                LoginView()
            } else if !auth.isEmailVerified {
                VerifyEmailView()
            } else {
                RootTabView()
            }
        }
        .task(id: auth.currentUserId) {
            guard let uid = auth.currentUserId else {
                // Signed out — stop sync, reset all stores
                cloudSync.stopAutoSync()
                workoutStore.reset()
                nutritionStore.reset()
                profileStore.reset()
                chatStore.reset()
                xpManager.reset()
                leaderboard.reset()
                reminderManager.reset()
                return
            }

            // 1. Switch all per-account stores to the new UID FIRST
            //    (clears any data from the previous account)
            workoutStore.switchAccount(to: uid)
            nutritionStore.switchAccount(to: uid)
            profileStore.switchAccount(to: uid)
            chatStore.switchAccount(to: uid)
            xpManager.load(uid: uid)
            reminderManager.load(uid: uid)

            // Hook XP awards to actions
            workoutStore.onWorkoutRecorded = { [weak xpManager] _ in
                xpManager?.award(.workoutCompleted)
            }
            nutritionStore.onMealLogged = { [weak xpManager] _ in
                xpManager?.award(.mealLogged)
            }

            // 2. Pull cloud data (overwrites local defaults with the account's real data)
            await cloudSync.pull(
                uid: uid,
                workoutStore: workoutStore,
                nutritionStore: nutritionStore,
                profileStore: profileStore,
                chatStore: chatStore,
                xpManager: xpManager
            )

            // 3. Load leaderboard data (username, friends)
            await leaderboard.load(uid: uid, displayName: profileStore.displayName)

            // 4. Update account cache
            var cached = accountCache.account(for: uid) ?? CachedAccount(
                id: uid,
                email: auth.currentUserEmail ?? "",
                displayName: profileStore.displayName,
                username: leaderboard.username,
                lastSignedInAt: Date()
            )
            cached.displayName = profileStore.displayName
            cached.username = leaderboard.username
            cached.photoData = profileStore.photoData.flatMap {
                compressForCache($0)
            }
            cached.lastSignedInAt = Date()
            accountCache.upsert(cached)

            // 5. Start auto-sync watching all stores
            cloudSync.startAutoSync(
                uid: uid,
                workoutStore: workoutStore,
                nutritionStore: nutritionStore,
                profileStore: profileStore,
                chatStore: chatStore,
                xpManager: xpManager
            )

            // 6. Start tutorial if this is a new account (per-UID completion key)
            tutorial.startIfNeeded(uid: uid)
        }
    }

    /// Compresses a photo to a tiny thumbnail for local account cache.
    private func compressForCache(_ data: Data) -> Data? {
#if canImport(UIKit)
        guard let image = UIImage(data: data) else { return nil }
        let maxDim: CGFloat = 80
        let size = image.size
        let scale = min(maxDim / size.width, maxDim / size.height, 1.0)
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: newSize)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: newSize)) }
        return resized.jpegData(compressionQuality: 0.5)
#else
        return data
#endif
    }
}
