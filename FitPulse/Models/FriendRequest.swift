//
//  FriendRequest.swift
//  FitPulse
//
//  Data models for the friend system: friend requests (pending / accepted /
//  rejected), the friend list, and per-week leaderboard snapshots.
//

import Foundation

// MARK: - Friend Request

enum FriendRequestStatus: String, Codable {
    case pending
    case accepted
    case rejected
}

struct FriendRequest: Identifiable, Codable {
    var id: String          // Firestore document ID
    var fromUID: String
    var fromUsername: String
    var fromDisplayName: String
    var toUID: String
    var status: FriendRequestStatus
    var sentAt: Date
    var respondedAt: Date?
}

// MARK: - Friend

struct Friend: Identifiable, Codable {
    var id: String          // their Firebase UID
    var username: String
    var displayName: String
    var xp: Int
    var weeklyXP: Int
    var level: Int
    var photoBase64: String?
}

// MARK: - Leaderboard Entry

struct LeaderboardEntry: Identifiable {
    var id: String          // UID
    var rank: Int
    var displayName: String
    var username: String
    var weeklyXP: Int
    var totalXP: Int
    var level: Int
    var photoBase64: String?
    var badges: [EarnedBadge]
    var isCurrentUser: Bool
}

// MARK: - Cached Account (multi-account switching)

struct CachedAccount: Identifiable, Codable {
    var id: String          // Firebase UID
    var email: String
    var displayName: String
    var username: String
    var photoData: Data?    // small local thumbnail
    var lastSignedInAt: Date
}
