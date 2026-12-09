//
//  WorkoutTrackerApp.swift
//  FitPulse
//
//  Main application entry point. Configures Firebase, initializes local &
//  cloud managers, injects environments, and applies the user's selected
//  appearance theme (Dark, Light, System).
//

import SwiftUI
import FirebaseCore

@main
struct WorkoutTrackerApp: App {
    // 1. Non-Firebase managers can safely be initialized right away
    @State private var workoutStore = WorkoutStore()
    @State private var nutritionStore = NutritionStore()
    @State private var musicPlayer = MusicPlayerManager()
    @State private var healthKit = HealthKitManager()
    @State private var profileStore = ProfileStore()
    @State private var chatStore = ChatStore()
    @State private var downloadedSongs = DownloadedSongsManager()
    @State private var tutorial = TutorialManager()
    @State private var xpManager = XPManager()
    @State private var reminderManager = ReminderManager()
    @State private var accountCache = AccountCacheManager()
    @State private var themeManager = ThemeManager()

    // 2. Declare Firebase managers, initialized after FirebaseApp.configure()
    @State private var authManager: AuthManager
    @State private var cloudSync: CloudSyncManager
    @State private var leaderboard: LeaderboardManager
    @State private var adminService: AdminService

    init() {
        // 3. Configure Firebase first thing, before anything else happens
        FirebaseApp.configure()

        // 4. Now that Firebase is awake, safely initialize the managers
        _authManager = State(wrappedValue: AuthManager())
        _cloudSync = State(wrappedValue: CloudSyncManager())
        _leaderboard = State(wrappedValue: LeaderboardManager())
        _adminService = State(wrappedValue: AdminService())
    }

    var body: some Scene {
        WindowGroup {
            AuthGateView()
                .environment(workoutStore)
                .environment(nutritionStore)
                .environment(musicPlayer)
                .environment(healthKit)
                .environment(profileStore)
                .environment(chatStore)
                .environment(authManager)
                .environment(cloudSync)
                .environment(downloadedSongs)
                .environment(tutorial)
                .environment(xpManager)
                .environment(leaderboard)
                .environment(reminderManager)
                .environment(accountCache)
                .environment(adminService)
                .environment(themeManager)
                .preferredColorScheme(themeManager.currentTheme.colorScheme)
                .task { await healthKit.syncAuthorizationState() }
        }
    }
}
