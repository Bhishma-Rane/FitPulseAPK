//
//  SettingsView.swift
//  FitPulse
//
//  Settings:
//  - Profile (local photo + name)
//  - Account & Switch Account
//  - Appearance (Dark Mode, Light Mode, System)
//  - Workout Reminders
//  - Admin Console
//  - Replay App Tour (redirects to Dashboard first)
//

import SwiftUI
import PhotosUI

struct SettingsView: View {
    @Environment(WorkoutStore.self) private var store
    @Environment(NutritionStore.self) private var nutrition
    @Environment(HealthKitManager.self) private var healthKit
    @Environment(ProfileStore.self) private var profile
    @Environment(ChatStore.self) private var chatStore
    @Environment(AuthManager.self) private var auth
    @Environment(CloudSyncManager.self) private var cloudSync
    @Environment(TutorialManager.self) private var tutorial
    @Environment(ThemeManager.self) private var themeManager
    @Environment(XPManager.self) private var xpManager

    @State private var showResetConfirm = false
    @State private var showClearHistoryConfirm = false
    @State private var showSignOutConfirm = false
    @State private var showAccountSwitcher = false
    @State private var exportItems: [URL]?
    @State private var selectedPhoto: PhotosPickerItem?

    @State private var expanded: Set<String> = []

    var body: some View {
        @Bindable var store = store
        @Bindable var nutrition = nutrition
        @Bindable var healthKit = healthKit
        @Bindable var profile = profile
        @Bindable var theme = themeManager

        NavigationStack {
            Form {
                profileSection(profile: profile)
                appearanceSection(theme: theme)
                accountSection

                Section("Reminders") {
                    NavigationLink {
                        ReminderSettingsView()
                    } label: {
                        Label("Workout Reminders", systemImage: "bell.badge")
                    }
                }

                foldable("Workout", key: "workout") {
                    Stepper("Rest between sets: \(store.restDurationSeconds)s",
                            value: $store.restDurationSeconds, in: 15...180, step: 5)
                    Toggle("Haptics", isOn: $store.hapticsEnabled)
                    Toggle("Sound effects", isOn: $store.soundEnabled)
                }

                foldable("Edit Weekly Plan", key: "plan") {
                    ForEach(store.week) { day in
                        NavigationLink(day.dayName) {
                            PlanEditorView(dayId: day.id)
                        }
                    }
                    Button("Reset Plan to Defaults", role: .destructive) { showResetConfirm = true }
                    Button("Clear Workout History", role: .destructive) { showClearHistoryConfirm = true }
                }

                foldable("Nutrition Goals", key: "nutrition") {
                    Stepper("Calorie goal: \(nutrition.dailyCalorieGoal) kcal",
                            value: $nutrition.dailyCalorieGoal, in: 1000...6000, step: 10)
                    Stepper("Protein goal: \(nutrition.proteinGoalG) g",
                            value: $nutrition.proteinGoalG, in: 0...400, step: 1)
                    Stepper("Carb goal: \(nutrition.carbGoalG) g",
                            value: $nutrition.carbGoalG, in: 0...600, step: 1)
                    Stepper("Fat goal: \(nutrition.fatGoalG) g",
                            value: $nutrition.fatGoalG, in: 0...300, step: 1)
                    NavigationLink {
                        ProfileGoalsView(nutrition: nutrition)
                    } label: {
                        Label("Calculate Goals & Target Weight", systemImage: "figure.arms.open")
                    }
                }

                foldable("Apple Health", key: "health") {
                    if !healthKit.isHealthDataAvailable {
                        Text("Apple Health isn't available on this device.")
                            .foregroundStyle(.secondary)
                    } else if healthKit.isAuthorized {
                        Toggle("Sync workouts & meals to Health", isOn: $healthKit.syncEnabled)
                        Label("Connected", systemImage: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                    } else {
                        Button("Connect Apple Health") {
                            Task { await healthKit.requestAuthorization() }
                        }
                        if let error = healthKit.lastError {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }
                }

                foldable("Export", key: "export") {
                    Button {
                        exportData()
                    } label: {
                        Label("Export My Data", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.history.isEmpty && nutrition.entries.isEmpty)
                    Text("Exports your workout history and food log as CSV files you can save or share.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                foldable("Help", key: "help") {
                    Button {
                        tutorial.replayFromSettings()
                    } label: {
                        Label("Replay App Tour", systemImage: "questionmark.circle")
                    }
                }

                foldable("About & Administration", key: "about") {
                    LabeledContent("Platform", value: "iOS • SwiftUI")
                    NavigationLink {
                        AdminView()
                    } label: {
                        Label("Admin Console", systemImage: "shield.lefthalf.filled")
                    }
                }
            }
            .navigationTitle("Settings")
            .confirmationDialog("Reset the weekly plan to the original defaults?", isPresented: $showResetConfirm, titleVisibility: .visible) {
                Button("Reset Plan", role: .destructive) { store.resetToDefaults() }
            }
            .confirmationDialog("Delete all saved workout history? This can't be undone.", isPresented: $showClearHistoryConfirm, titleVisibility: .visible) {
                Button("Clear History", role: .destructive) { store.clearHistory() }
            }
            .confirmationDialog("Sign out? Your data stays saved to your account.", isPresented: $showSignOutConfirm, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) {
                    cloudSync.stopAutoSync()
                    auth.signOut()
                }
            }
            .sheet(item: Binding(
                get: { exportItems.map { ExportPayload(urls: $0) } },
                set: { exportItems = $0?.urls }
            )) { payload in
                ShareSheet(items: payload.urls)
            }
            .sheet(isPresented: $showAccountSwitcher) {
                AccountSwitcherView()
            }
            .onChange(of: selectedPhoto) { _, newItem in
                Task { await loadPhoto(newItem) }
            }
        }
    }

    // MARK: - Sections

    private func appearanceSection(theme: ThemeManager) -> some View {
        Section("Appearance") {
            Picker("Theme", selection: Bindable(theme).currentTheme) {
                ForEach(AppTheme.allCases) { item in
                    Label(item.rawValue, systemImage: item.icon).tag(item)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    private func profileSection(profile: ProfileStore) -> some View {
        Section("Profile") {
            HStack(spacing: 16) {
                AvatarView(diameter: 64)
                VStack(alignment: .leading, spacing: 8) {
                    TextField("Your name", text: Binding(
                        get: { profile.displayName },
                        set: { profile.displayName = $0 }
                    ))
                    .textFieldStyle(.roundedBorder)

                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label(profile.photoData == nil ? "Add Photo" : "Change Photo", systemImage: "photo")
                            .font(.caption)
                    }
                }
            }
            if profile.photoData != nil {
                Button("Remove Photo", role: .destructive) { profile.clearPhoto() }
                    .font(.caption)
            }
        }
    }

    private var accountSection: some View {
        Section("Account") {
            if let email = auth.currentUserEmail {
                LabeledContent("Email", value: email)
                if auth.isEmailVerified {
                    Label("Email verified", systemImage: "checkmark.seal.fill")
                        .font(.caption)
                        .foregroundStyle(.green)
                }

                Button {
                    showAccountSwitcher = true
                } label: {
                    Label("Switch Account", systemImage: "arrow.left.arrow.right")
                }

                Button {
                    if let uid = auth.currentUserId {
                        Task {
                            await cloudSync.push(
                                uid: uid,
                                workoutStore: store,
                                nutritionStore: nutrition,
                                profileStore: profile,
                                chatStore: chatStore,
                                xpManager: xpManager
                            )
                        }
                    }
                } label: {
                    if cloudSync.isSyncing {
                        HStack { ProgressView(); Text("Syncing…") }
                    } else {
                        Label("Sync Now", systemImage: "icloud.and.arrow.up")
                    }
                }
                if let lastSync = cloudSync.lastSyncedAt {
                    Text("Last synced \(lastSync.formatted(date: .omitted, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button("Sign Out", role: .destructive) { showSignOutConfirm = true }
            }
        }
    }

    @ViewBuilder
    private func foldable<Content: View>(_ title: String, key: String, @ViewBuilder content: @escaping () -> Content) -> some View {
        Section {
            DisclosureGroup(isExpanded: Binding(
                get: { expanded.contains(key) },
                set: { isOpen in
                    if isOpen { expanded.insert(key) } else { expanded.remove(key) }
                }
            )) {
                content()
            } label: {
                Text(title).font(.headline)
            }
        }
    }

    // MARK: - Actions

    private func loadPhoto(_ item: PhotosPickerItem?) async {
        guard let item, let data = try? await item.loadTransferable(type: Data.self) else { return }
        profile.setPhotoData(data)
    }

    private func exportData() {
        let tmp = FileManager.default.temporaryDirectory
        var urls: [URL] = []

        if !store.history.isEmpty {
            let workoutURL = tmp.appendingPathComponent("workout_history.csv")
            try? store.historyCSV().write(to: workoutURL, atomically: true, encoding: .utf8)
            urls.append(workoutURL)
        }

        if !nutrition.entries.isEmpty {
            let nutritionURL = tmp.appendingPathComponent("nutrition_log.csv")
            try? nutrition.entriesCSV().write(to: nutritionURL, atomically: true, encoding: .utf8)
            urls.append(nutritionURL)
        }

        guard !urls.isEmpty else { return }
        exportItems = urls
    }
}

private struct ExportPayload: Identifiable {
    let urls: [URL]
    var id: String { urls.map(\.absoluteString).joined() }
}
