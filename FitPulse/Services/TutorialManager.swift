//
//  TutorialManager.swift
//  FitPulse
//
//  Drives the first-run guided tour. Per-account completion state (keyed by
//  UID). The tour always starts from the Dashboard tab.
//
//  Bug fixes:
//  - replayFromSettings() sets selectedTab = .dashboard BEFORE starting so
//    the tutorial begins from Home, not wherever the user was.
//  - startIfNeeded() now checks the tutorial key directly — does NOT skip
//    for new accounts that happen to have cloud data synced.
//

import SwiftUI
import Observation

enum AppTab: Hashable {
    case dashboard, workout, nutrition, aiCoach, chat, music, history, settings, leaderboard
}

/// Things on screen that a tour step can spotlight. Views mark themselves
/// with `.tutorialTarget(_:)`.
enum TutorialTarget: Hashable {
    case highlights, workoutDays, addFood, downloadedSongs
}

/// Real user actions that can complete an interactive step.
enum TutorialEvent: Equatable {
    case closedAddFood
}

struct TutorialStep: Identifiable {
    enum Completion {
        case next
        case event(TutorialEvent)
    }

    let id: Int
    let tab: AppTab
    let icon: String
    let title: String
    let message: String
    var target: TutorialTarget? = nil
    var completion: Completion = .next

    var isAction: Bool {
        if case .event = completion { return true }
        return false
    }
}

@Observable
final class TutorialManager {

    /// The selected tab. Bound to the TabView so the tour can switch screens.
    var selectedTab: AppTab = .dashboard

    private(set) var isActive = false
    private(set) var stepIndex = 0

    let steps: [TutorialStep] = [
        TutorialStep(
            id: 0, tab: .dashboard, icon: "hand.wave.fill",
            title: "Welcome to FitPulse",
            message: "A 30-second tour of the essentials. Everything you log is saved to your account, so it follows you to any device."
        ),
        TutorialStep(
            id: 1, tab: .dashboard, icon: "chart.line.uptrend.xyaxis",
            title: "Your trends at a glance",
            message: "Highlights show how the last week or month compares with the one before — workouts, calories, protein, and (with Apple Health connected) steps and weight.",
            target: .highlights
        ),
        TutorialStep(
            id: 2, tab: .workout, icon: "figure.strengthtraining.traditional",
            title: "Pick a day, start training",
            message: "Tap any day to see its routine and begin. Every set you finish is saved to History automatically.",
            target: .workoutDays
        ),
        TutorialStep(
            id: 3, tab: .nutrition, icon: "fork.knife",
            title: "Try logging a meal",
            message: "Tap the highlighted ⊕. In the form, you can snap a photo or describe what you ate and AI fills in the macros. Close the form when you're done looking.",
            target: .addFood,
            completion: .event(.closedAddFood)
        ),
        TutorialStep(
            id: 4, tab: .aiCoach, icon: "sparkles",
            title: "Your AI coach",
            message: "Describe your goals and equipment, and the coach builds a full weekly routine you can apply with one tap."
        ),
        TutorialStep(
            id: 5, tab: .chat, icon: "bubble.left.and.bubble.right.fill",
            title: "Ask the coach anything",
            message: "Form tips, exercise swaps, nutrition questions — your conversation is saved to your account too."
        ),
        TutorialStep(
            id: 6, tab: .leaderboard, icon: "trophy.fill",
            title: "Compete with friends",
            message: "Add friends by their @handle or scan their QR code. Earn XP for every workout and meal, and compete on the weekly leaderboard."
        ),
        TutorialStep(
            id: 7, tab: .music, icon: "music.note",
            title: "Workout music",
            message: "No Apple Music? Tap the download button on a song here once and it plays offline.",
            target: .downloadedSongs
        ),
        TutorialStep(
            id: 8, tab: .settings, icon: "gearshape.fill",
            title: "Make it yours",
            message: "Set your photo, goals and units, reminders, and connect Apple Health here. You can replay this tour any time from Settings."
        )
    ]

    private var uid: String?

    var currentStep: TutorialStep? {
        isActive ? steps[stepIndex] : nil
    }

    var isLastStep: Bool { stepIndex == steps.count - 1 }

    // MARK: - Lifecycle

    /// Starts the tour automatically, once per account.
    /// Does NOT check hasExistingData — the per-UID key is the sole gate.
    func startIfNeeded(uid: String) {
        self.uid = uid
        guard !UserDefaults.standard.bool(forKey: Self.key(for: uid)) else { return }
        // Always start from Dashboard
        selectedTab = .dashboard
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
            self.start()
        }
    }

    /// Starts (or replays) the tour from the beginning from any screen.
    func start() {
        stepIndex = 0
        selectedTab = steps[0].tab
        isActive = true
    }

    /// Replays the tour ensuring we navigate to Dashboard first.
    /// Call this from the Settings "Replay App Tour" button.
    func replayFromSettings() {
        // Switch to Dashboard tab immediately, then begin tour
        selectedTab = .dashboard
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            self.stepIndex = 0
            self.isActive = true
        }
    }

    func next() {
        guard isActive else { return }
        if stepIndex + 1 < steps.count {
            stepIndex += 1
            selectedTab = steps[stepIndex].tab
        } else {
            finish()
        }
    }

    func back() {
        guard isActive, stepIndex > 0 else { return }
        stepIndex -= 1
        selectedTab = steps[stepIndex].tab
    }

    func finish() {
        isActive = false
        if let uid { UserDefaults.standard.set(true, forKey: Self.key(for: uid)) }
        selectedTab = .dashboard
    }

    /// Called by views when the user does something an interactive step is waiting for.
    func fire(_ event: TutorialEvent) {
        guard let step = currentStep, case .event(let expected) = step.completion, expected == event else { return }
        next()
    }

    private static func key(for uid: String) -> String { "tutorialCompleted.\(uid)" }
}
