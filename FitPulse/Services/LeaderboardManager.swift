//
//  LeaderboardManager.swift
//  FitPulse
//
//  Manages the friend/leaderboard system:
//  - Username handles (auto-generated, user-customisable)
//  - Friend requests (search by handle, QR code, push notification on request)
//  - Weekly XP leaderboard among friends
//  - Weekly winner processing and badge/XP awards
//
//  Firestore structure:
//    users/{uid}
//      .username         String   "@bhishma_42"
//      .displayName      String
//      .xp               Int
//      .weeklyXP         Int
//      .level            Int
//
//    friendRequests/{requestId}
//      .fromUID, .fromUsername, .fromDisplayName
//      .toUID, .status, .sentAt, .respondedAt
//
//    friends/{uid}/list/{friendUID}   (accepted only)
//

import Foundation
import Observation
import FirebaseFirestore

@Observable
final class LeaderboardManager {

    private(set) var username: String = ""
    private(set) var pendingRequests: [FriendRequest] = []
    private(set) var friends: [Friend] = []
    private(set) var leaderboardEntries: [LeaderboardEntry] = []
    private(set) var isLoading = false
    var errorMessage: String?

    private var uid: String?
    private var db: Firestore { Firestore.firestore() }
    private var requestsListener: ListenerRegistration?

    // MARK: - Load / Switch Account

    func load(uid: String, displayName: String) async {
        self.uid = uid
        await fetchOrCreateUsername(uid: uid, displayName: displayName)
        await fetchFriends()
        startListeningForRequests()
    }

    func reset() {
        uid = nil
        username = ""
        pendingRequests = []
        friends = []
        leaderboardEntries = []
        requestsListener?.remove()
        requestsListener = nil
    }

    // MARK: - Username

    /// Fetches existing username from Firestore, or generates a new one.
    private func fetchOrCreateUsername(uid: String, displayName: String) async {
        do {
            let doc = try await db.collection("users").document(uid).getDocument()
            if let existing = doc.get("username") as? String, !existing.isEmpty {
                username = existing
            } else {
                // Generate handle from displayName: strip spaces, lowercase, add 4-digit suffix
                let base = displayName
                    .lowercased()
                    .components(separatedBy: .alphanumerics.inverted)
                    .joined()
                    .prefix(12)
                let suffix = Int.random(in: 1000...9999)
                let generated = "@\(base.isEmpty ? "user" : base)_\(suffix)"
                try await db.collection("users").document(uid).setData(
                    ["username": generated], merge: true
                )
                username = generated
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Lets the user change their username handle.
    func updateUsername(_ newHandle: String) async -> Bool {
        guard let uid else { return false }
        let clean = "@" + newHandle
            .lowercased()
            .components(separatedBy: .alphanumerics.union(.init(charactersIn: "_")).inverted)
            .joined()
        guard clean.count >= 2 else { return false }

        // Check uniqueness
        do {
            let existing = try await db.collection("users")
                .whereField("username", isEqualTo: clean)
                .getDocuments()
            guard existing.documents.isEmpty else {
                errorMessage = "That handle is already taken."
                return false
            }
            try await db.collection("users").document(uid).setData(["username": clean], merge: true)
            username = clean
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Friend Requests

    /// Sends a friend request by username handle. Also triggers a push notification.
    func sendFriendRequest(toHandle handle: String) async -> Bool {
        guard let uid else { return false }

        do {
            // Look up the target UID by handle
            let results = try await db.collection("users")
                .whereField("username", isEqualTo: handle)
                .getDocuments()
            guard let targetDoc = results.documents.first else {
                errorMessage = "No user found with handle \(handle)."
                return false
            }
            let toUID = targetDoc.documentID
            guard toUID != uid else {
                errorMessage = "You can't add yourself."
                return false
            }

            // Check for existing request
            let existing = try await db.collection("friendRequests")
                .whereField("fromUID", isEqualTo: uid)
                .whereField("toUID", isEqualTo: toUID)
                .whereField("status", isEqualTo: "pending")
                .getDocuments()
            guard existing.documents.isEmpty else {
                errorMessage = "You already sent a request to this user."
                return false
            }

            let fromDisplayName = try await db.collection("users").document(uid)
                .getDocument().get("displayName") as? String ?? ""

            let requestData: [String: Any] = [
                "fromUID": uid,
                "fromUsername": username,
                "fromDisplayName": fromDisplayName,
                "toUID": toUID,
                "status": "pending",
                "sentAt": FieldValue.serverTimestamp()
            ]
            try await db.collection("friendRequests").addDocument(data: requestData)

            // Send push notification via FCM (requires Cloud Functions on the backend;
            // here we write a "notifications" subcollection that a Cloud Function can read)
            let notifData: [String: Any] = [
                "type": "friendRequest",
                "fromUsername": username,
                "fromDisplayName": fromDisplayName,
                "sentAt": FieldValue.serverTimestamp()
            ]
            try await db.collection("users").document(toUID)
                .collection("notifications").addDocument(data: notifData)

            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    /// Approves or rejects a friend request.
    func respond(to request: FriendRequest, accept: Bool) async {
        guard let uid else { return }
        do {
            let status = accept ? "accepted" : "rejected"
            try await db.collection("friendRequests").document(request.id).updateData([
                "status": status,
                "respondedAt": FieldValue.serverTimestamp()
            ])

            if accept {
                // Add to both users' friend lists
                try await db.collection("friends").document(uid)
                    .collection("list").document(request.fromUID).setData([
                        "uid": request.fromUID,
                        "addedAt": FieldValue.serverTimestamp()
                    ])
                try await db.collection("friends").document(request.fromUID)
                    .collection("list").document(uid).setData([
                        "uid": uid,
                        "addedAt": FieldValue.serverTimestamp()
                    ])
                await fetchFriends()
            }

            // Remove from pending list
            pendingRequests.removeAll { $0.id == request.id }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func removeFriend(uid friendUID: String) async {
        guard let uid else { return }
        do {
            try await db.collection("friends").document(uid)
                .collection("list").document(friendUID).delete()
            try await db.collection("friends").document(friendUID)
                .collection("list").document(uid).delete()
            friends.removeAll { $0.id == friendUID }
            leaderboardEntries.removeAll { $0.id == friendUID }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Live listener for incoming requests

    private func startListeningForRequests() {
        guard let uid else { return }
        requestsListener?.remove()
        requestsListener = db.collection("friendRequests")
            .whereField("toUID", isEqualTo: uid)
            .whereField("status", isEqualTo: "pending")
            .addSnapshotListener { [weak self] snapshot, _ in
                guard let docs = snapshot?.documents else { return }
                self?.pendingRequests = docs.compactMap { doc -> FriendRequest? in
                    let d = doc.data()
                    guard
                        let fromUID = d["fromUID"] as? String,
                        let fromUsername = d["fromUsername"] as? String,
                        let fromDisplayName = d["fromDisplayName"] as? String,
                        let toUID = d["toUID"] as? String,
                        let statusRaw = d["status"] as? String,
                        let status = FriendRequestStatus(rawValue: statusRaw),
                        let ts = (d["sentAt"] as? Timestamp)?.dateValue()
                    else { return nil }
                    return FriendRequest(
                        id: doc.documentID,
                        fromUID: fromUID,
                        fromUsername: fromUsername,
                        fromDisplayName: fromDisplayName,
                        toUID: toUID,
                        status: status,
                        sentAt: ts
                    )
                }
            }
    }

    // MARK: - Leaderboard

    func fetchFriends() async {
        guard let uid else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let friendDocs = try await db.collection("friends").document(uid)
                .collection("list").getDocuments()
            let friendUIDs = friendDocs.documents.compactMap { $0.get("uid") as? String }

            var entries: [LeaderboardEntry] = []

            // Fetch own stats first
            if let selfDoc = try? await db.collection("users").document(uid).getDocument() {
                let entry = leaderboardEntry(from: selfDoc, isCurrentUser: true)
                entries.append(entry)
            }

            // Batch fetch friend stats (Firestore "in" query limited to 30 items)
            for batch in friendUIDs.chunked(into: 30) {
                let docs = try await db.collection("users")
                    .whereField(FieldPath.documentID(), in: batch)
                    .getDocuments()
                for doc in docs.documents {
                    let entry = leaderboardEntry(from: doc, isCurrentUser: false)
                    entries.append(entry)
                }
            }

            // Sort by weekly XP descending, assign ranks
            entries.sort { $0.weeklyXP > $1.weeklyXP }
            for (idx, _) in entries.enumerated() {
                entries[idx] = LeaderboardEntry(
                    id: entries[idx].id,
                    rank: idx + 1,
                    displayName: entries[idx].displayName,
                    username: entries[idx].username,
                    weeklyXP: entries[idx].weeklyXP,
                    totalXP: entries[idx].totalXP,
                    level: entries[idx].level,
                    photoBase64: entries[idx].photoBase64,
                    badges: entries[idx].badges,
                    isCurrentUser: entries[idx].isCurrentUser
                )
            }

            leaderboardEntries = entries

            // Build Friend objects too
            friends = entries.filter { !$0.isCurrentUser }.map { entry in
                Friend(id: entry.id, username: entry.username, displayName: entry.displayName,
                       xp: entry.totalXP, weeklyXP: entry.weeklyXP, level: entry.level,
                       photoBase64: entry.photoBase64)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func leaderboardEntry(from doc: DocumentSnapshot, isCurrentUser: Bool) -> LeaderboardEntry {
        let d = doc.data() ?? [:]
        var badges: [EarnedBadge] = []
        if let badgesJSON = d["badges"] as? String,
           let data = badgesJSON.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([EarnedBadge].self, from: data) {
            badges = decoded
        }
        return LeaderboardEntry(
            id: doc.documentID,
            rank: 0,
            displayName: d["displayName"] as? String ?? "Unknown",
            username: d["username"] as? String ?? "@user",
            weeklyXP: d["weeklyXP"] as? Int ?? 0,
            totalXP: d["xp"] as? Int ?? 0,
            level: d["level"] as? Int ?? 0,
            photoBase64: d["photoBase64"] as? String,
            badges: badges,
            isCurrentUser: isCurrentUser
        )
    }

    // MARK: - QR Code Data

    /// Returns a string to encode as a QR code for friend-adding.
    func qrCodePayload() -> String {
        "fitpulse://add-friend/\(username)"
    }

    /// Parses a QR scan result and extracts the username handle.
    static func handleFromQRPayload(_ payload: String) -> String? {
        guard payload.hasPrefix("fitpulse://add-friend/") else { return nil }
        let handle = String(payload.dropFirst("fitpulse://add-friend/".count))
        return handle.isEmpty ? nil : handle
    }
}

// MARK: - Array chunking helper

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
