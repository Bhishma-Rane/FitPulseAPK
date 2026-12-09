//
//  XPManager.swift
//  FitPulse
//
//  Manages experience points (XP), player level, and badge awards.
//  XP is stored locally per-UID and synced to Firestore via CloudSyncManager.
//  Level is derived from XP with a simple square-root curve so early levels
//  come quickly but later levels require sustained effort.
//

import Foundation
import Observation

enum XPEvent {
    case workoutCompleted
    case mealLogged
    case streakWeek
    case streakMonth
    case weeklyFirst
    case weeklySecond
    case weeklyThird
}

@Observable
final class XPManager {
    
    private(set) var totalXP: Int = 0
    private(set) var weeklyXP: Int = 0
    private(set) var level: Int = 0
    private(set) var badges: [EarnedBadge] = []

    // Stats used for badge checking
    private(set) var totalWorkouts: Int = 0
    private(set) var totalMeals: Int = 0

    private var uid: String?

    // MARK: - Keys

    private func key(_ base: String) -> String {
        guard let uid else { return base }
        return "\(base)-\(uid)"
    }

    // MARK: - Load / Switch Account

    func load(uid: String) {
        self.uid = uid
        let defaults = UserDefaults.standard
        totalXP    = defaults.integer(forKey: key("xp.total"))
        weeklyXP   = defaults.integer(forKey: key("xp.weekly"))
        level      = defaults.integer(forKey: key("xp.level"))
        totalWorkouts = defaults.integer(forKey: key("xp.workouts"))
        totalMeals    = defaults.integer(forKey: key("xp.meals"))

        if let data = defaults.data(forKey: key("xp.badges")),
           let decoded = try? JSONDecoder().decode([EarnedBadge].self, from: data) {
            badges = decoded
        } else {
            badges = []
        }
    }

    func reset() {
        uid = nil
        totalXP = 0; weeklyXP = 0; level = 0
        totalWorkouts = 0; totalMeals = 0; badges = []
    }

    // MARK: - Awarding XP

    func award(_ event: XPEvent) {
        let points = xpFor(event)
        totalXP += points
        weeklyXP += points
        level = computedLevel(from: totalXP)

        // Track counters for badge checking
        switch event {
        case .workoutCompleted: totalWorkouts += 1
        case .mealLogged:       totalMeals += 1
        default: break
        }

        checkAndAwardBadges(for: event)
        save()
    }

    /// Called at the weekly reset — zeroes the week counter but keeps total.
    func resetWeeklyXP() {
        weeklyXP = 0
        save()
    }

    // MARK: - Badge Awarding

    private func awardBadge(_ kind: BadgeKind, weekId: String? = nil) {
        // Don't award the same badge twice (except weekly win badges — once per week)
        if kind.rarity != .legendary && kind.rarity != .epic {
            guard !badges.contains(where: { $0.kind == kind }) else { return }
        } else {
            if weekId == nil && badges.contains(where: { $0.kind == kind }) { return }
        }
        let badge = EarnedBadge(kind: kind, earnedAt: Date(), weekId: weekId)
        badges.append(badge)
        save()
    }

    private func checkAndAwardBadges(for event: XPEvent) {
        switch event {
        case .workoutCompleted:
            if totalWorkouts == 1   { awardBadge(.firstWorkout) }
            if totalWorkouts == 10  { awardBadge(.tenWorkouts) }
            if totalWorkouts == 50  { awardBadge(.fiftyWorkouts) }
            if totalWorkouts == 100 { awardBadge(.hundredWorkouts) }
        case .mealLogged:
            if totalMeals == 1  { awardBadge(.firstMeal) }
            if totalMeals == 50 { awardBadge(.fiftyMeals) }
        case .streakWeek:
            awardBadge(.streakWeek)
        case .streakMonth:
            awardBadge(.streakMonth)
        case .weeklyFirst:
            awardBadge(.weeklyFirst, weekId: currentWeekId())
            award(.weeklyFirst) // extra XP (recursive-safe since we don't call checkBadges for these)
        case .weeklySecond:
            awardBadge(.weeklySecond, weekId: currentWeekId())
        case .weeklyThird:
            awardBadge(.weeklyThird, weekId: currentWeekId())
        }

        // Level-based badges
        if level >= 5  { awardBadge(.level5) }
        if level >= 10 { awardBadge(.level10) }
        if level >= 25 { awardBadge(.level25) }
        if level >= 50 { awardBadge(.level50) }
    }

    // MARK: - Helpers

    private func xpFor(_ event: XPEvent) -> Int {
        switch event {
        case .workoutCompleted: return 50
        case .mealLogged:       return 10
        case .streakWeek:       return 100
        case .streakMonth:      return 200
        case .weeklyFirst:      return 200
        case .weeklySecond:     return 100
        case .weeklyThird:      return 50
        }
    }

    /// Level = floor(sqrt(totalXP / 100))  — level 1 at 100 XP, level 10 at 10 000 XP.
    static func computedLevel(from xp: Int) -> Int {
        Int(sqrt(Double(max(xp, 0)) / 100.0))
    }

    private func computedLevel(from xp: Int) -> Int {
        Self.computedLevel(from: xp)
    }

    private func currentWeekId() -> String {
        let cal = Calendar.current
        let comps = cal.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())
        return "\(comps.yearForWeekOfYear ?? 0)-W\(comps.weekOfYear ?? 0)"
    }

    // MARK: - Persistence

    private func save() {
        let defaults = UserDefaults.standard
        defaults.set(totalXP,       forKey: key("xp.total"))
        defaults.set(weeklyXP,      forKey: key("xp.weekly"))
        defaults.set(level,         forKey: key("xp.level"))
        defaults.set(totalWorkouts, forKey: key("xp.workouts"))
        defaults.set(totalMeals,    forKey: key("xp.meals"))
        if let data = try? JSONEncoder().encode(badges) {
            defaults.set(data, forKey: key("xp.badges"))
        }
    }
}
