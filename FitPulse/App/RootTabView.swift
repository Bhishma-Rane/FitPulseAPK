//
//  RootTabView.swift
//  FitPulse
//
//  Main app navigation tabs, including Leaderboard. Supports first-run tour
//  spotlight overlay.
//

import SwiftUI

struct RootTabView: View {
    @Environment(TutorialManager.self) private var tutorial
    @Environment(AuthManager.self) private var auth
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(NutritionStore.self) private var nutritionStore
    @Environment(CloudSyncManager.self) private var cloudSync

    var body: some View {
        @Bindable var tutorial = tutorial

        TabView(selection: $tutorial.selectedTab) {
            DashboardView()
                .tabItem { Label("Dashboard", systemImage: "square.grid.2x2.fill") }
                .tag(AppTab.dashboard)

            NavigationStack {
                DaySelectView()
            }
            .tabItem { Label("Workout", systemImage: "figure.strengthtraining.traditional") }
            .tag(AppTab.workout)

            NutritionHomeView()
                .tabItem { Label("Nutrition", systemImage: "fork.knife") }
                .tag(AppTab.nutrition)

            AICoachView()
                .tabItem { Label("AI Coach", systemImage: "sparkles") }
                .tag(AppTab.aiCoach)

            ChatView()
                .tabItem { Label("Chat", systemImage: "bubble.left.and.bubble.right.fill") }
                .tag(AppTab.chat)

            LeaderboardView()
                .tabItem { Label("Leaderboard", systemImage: "trophy.fill") }
                .tag(AppTab.leaderboard)

            MusicPlayerView()
                .tabItem { Label("Music", systemImage: "music.note") }
                .tag(AppTab.music)

            HistoryView()
                .tabItem { Label("History", systemImage: "chart.bar.fill") }
                .tag(AppTab.history)

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                .tag(AppTab.settings)
        }
        .overlayPreferenceValue(TutorialAnchorKey.self) { anchors in
            TutorialOverlay(anchors: anchors)
        }
        .animation(.easeInOut(duration: 0.25), value: tutorial.isActive)
        .task {
            if let uid = auth.currentUserId {
                tutorial.startIfNeeded(uid: uid)
            }
        }
    }
}
