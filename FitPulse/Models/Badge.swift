//
//  Badge.swift
//  FitPulse
//
//  Collectible badges awarded for achievements (weekly leaderboard wins,
//  workout milestones, nutrition streaks, etc.). Displayed on the user's
//  profile like Discord badges — rare ones are worth showing off.
//

import Foundation
import SwiftUI

// MARK: - Badge Rarity

enum BadgeRarity: String, Codable, CaseIterable {
    case common
    case uncommon
    case rare
    case epic
    case legendary

    var label: String {
        switch self {
        case .common:    "Common"
        case .uncommon:  "Uncommon"
        case .rare:      "Rare"
        case .epic:      "Epic"
        case .legendary: "Legendary"
        }
    }

    var color: Color {
        switch self {
        case .common:    Color.gray
        case .uncommon:  Color.green
        case .rare:      Color.blue
        case .epic:      Color.purple
        case .legendary: Color.orange
        }
    }

    var glowColor: Color { color.opacity(0.6) }
}

// MARK: - Badge Kind

enum BadgeKind: String, Codable, CaseIterable {
    // Leaderboard wins
    case weeklyFirst
    case weeklySecond
    case weeklyThird
    // Workout milestones
    case firstWorkout
    case tenWorkouts
    case fiftyWorkouts
    case hundredWorkouts
    case streakWeek
    case streakMonth
    // Nutrition milestones
    case firstMeal
    case fiftyMeals
    // XP milestones
    case level5
    case level10
    case level25
    case level50

    var name: String {
        switch self {
        case .weeklyFirst:     "Gold Champion"
        case .weeklySecond:    "Silver Challenger"
        case .weeklyThird:     "Bronze Warrior"
        case .firstWorkout:    "First Rep"
        case .tenWorkouts:     "Getting Warmed Up"
        case .fiftyWorkouts:   "Dedicated Athlete"
        case .hundredWorkouts: "Century Club"
        case .streakWeek:      "7-Day Streak"
        case .streakMonth:     "30-Day Grind"
        case .firstMeal:       "Fueled Up"
        case .fiftyMeals:      "Nutrition Pro"
        case .level5:          "Rising Star"
        case .level10:         "Elite Trainee"
        case .level25:         "FitPulse Legend"
        case .level50:         "Mythic Titan"
        }
    }

    var description: String {
        switch self {
        case .weeklyFirst:     "Finished #1 on the weekly leaderboard"
        case .weeklySecond:    "Finished #2 on the weekly leaderboard"
        case .weeklyThird:     "Finished #3 on the weekly leaderboard"
        case .firstWorkout:    "Completed your first workout"
        case .tenWorkouts:     "Completed 10 workouts"
        case .fiftyWorkouts:   "Completed 50 workouts"
        case .hundredWorkouts: "Completed 100 workouts"
        case .streakWeek:      "Maintained a 7-day workout streak"
        case .streakMonth:     "Maintained a 30-day workout streak"
        case .firstMeal:       "Logged your first meal"
        case .fiftyMeals:      "Logged 50 meals"
        case .level5:          "Reached Level 5"
        case .level10:         "Reached Level 10"
        case .level25:         "Reached Level 25"
        case .level50:         "Reached Level 50"
        }
    }

    var icon: String {
        switch self {
        case .weeklyFirst:     "trophy.fill"
        case .weeklySecond:    "medal.fill"
        case .weeklyThird:     "rosette"
        case .firstWorkout:    "figure.strengthtraining.traditional"
        case .tenWorkouts:     "flame.fill"
        case .fiftyWorkouts:   "bolt.fill"
        case .hundredWorkouts: "star.circle.fill"
        case .streakWeek:      "7.circle.fill"
        case .streakMonth:     "calendar.badge.checkmark"
        case .firstMeal:       "fork.knife"
        case .fiftyMeals:      "leaf.fill"
        case .level5:          "5.circle.fill"
        case .level10:         "10.circle.fill"
        case .level25:         "25.circle.fill"
        case .level50:         "50.circle.fill"
        }
    }

    var rarity: BadgeRarity {
        switch self {
        case .weeklyFirst:     .legendary
        case .weeklySecond:    .epic
        case .weeklyThird:     .rare
        case .firstWorkout:    .common
        case .tenWorkouts:     .common
        case .fiftyWorkouts:   .uncommon
        case .hundredWorkouts: .rare
        case .streakWeek:      .uncommon
        case .streakMonth:     .epic
        case .firstMeal:       .common
        case .fiftyMeals:      .uncommon
        case .level5:          .common
        case .level10:         .uncommon
        case .level25:         .rare
        case .level50:         .legendary
        }
    }
}

// MARK: - Earned Badge

struct EarnedBadge: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var kind: BadgeKind
    var earnedAt: Date
    var weekId: String? // set for weekly leaderboard badges

    var name: String       { kind.name }
    var description: String { kind.description }
    var icon: String       { kind.icon }
    var rarity: BadgeRarity { kind.rarity }
}
