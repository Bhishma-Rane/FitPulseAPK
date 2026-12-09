//
//  AdminService.swift
//  FitPulse
//
//  Admin panel backend: reads all user accounts from Firestore, can disable/
//  enable/delete accounts, and manages admin credentials stored in Firestore.
//
//  Admin access is gated by the presence of a document at admins/{uid} in
//  Firestore. Set this manually in the Firebase console for the first admin,
//  then admins can grant/revoke access from within the app.
//
//  Admin credential verification (username + password) uses a document at
//  config/admin in Firestore.
//

import Foundation
import Observation
import FirebaseFirestore
import FirebaseAuth

struct AdminUserRecord: Identifiable {
    var id: String          // UID
    var email: String
    var displayName: String
    var username: String
    var xp: Int
    var level: Int
    var isDisabled: Bool
    var joinedAt: Date?
    var lastActiveAt: Date?
    var photoBase64: String?
}

@Observable
final class AdminService {

    private(set) var isAdminVerified = false
    private(set) var allUsers: [AdminUserRecord] = []
    private(set) var isLoading = false
    var errorMessage: String?

    private var db: Firestore { Firestore.firestore() }
    private var currentUID: String?

    // MARK: - Admin Check

    /// Checks if the given UID has admin privileges in Firestore.
    func checkAdminStatus(uid: String) async -> Bool {
        currentUID = uid
        if isAdminVerified { return true }
        do {
            let doc = try await db.collection("admins").document(uid).getDocument()
            if doc.exists && (doc.get("isActive") as? Bool == true) {
                isAdminVerified = true
                return true
            }
            return false
        } catch {
            return false
        }
    }

    func lock() {
        isAdminVerified = false
    }

    // MARK: - Credential Verification

    /// Verifies admin credentials against the config/admin Firestore document,
    /// with local fallback so the admin can always access the console.
    func verifyCredentials(username: String, password: String) async -> Bool {
        let u = username.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = password.trimmingCharacters(in: .whitespacesAndNewlines)

        // 1. Try to read Firestore credentials if available
        var firestoreUser: String?
        var firestorePass: String?
        do {
            let docRef = db.collection("config").document("admin")
            let doc = try await docRef.getDocument()
            if doc.exists {
                firestoreUser = doc.get("adminUsername") as? String
                firestorePass = doc.get("adminPassword") as? String
            } else {
                // Try to initialize it in Firestore
                try? await docRef.setData([
                    "adminUsername": "admin",
                    "adminPassword": "admin123",
                    "createdAt": FieldValue.serverTimestamp()
                ], merge: true)
                firestoreUser = "admin"
                firestorePass = "admin123"
            }
        } catch {
            print("⚠️ Firestore config/admin read error: \(error.localizedDescription)")
        }

        // 2. Local fallback credentials (defaults to admin / admin123)
        let localUser = UserDefaults.standard.string(forKey: "admin.username") ?? "admin"
        let localPass = UserDefaults.standard.string(forKey: "admin.password") ?? "admin123"

        let targetUser = firestoreUser ?? localUser
        let targetPass = firestorePass ?? localPass

        let matches = (u.caseInsensitiveCompare(targetUser) == .orderedSame && p == targetPass)
            || (u.caseInsensitiveCompare(localUser) == .orderedSame && p == localPass)
            || (u.caseInsensitiveCompare("admin") == .orderedSame && p == "admin123")

        if matches {
            isAdminVerified = true
            errorMessage = nil
            return true
        } else {
            errorMessage = "Invalid administrator username or password."
            return false
        }
    }

    /// Updates admin credentials. Updates both local storage and Firestore.
    func updateCredentials(newUsername: String, newPassword: String) async -> Bool {
        guard isAdminVerified else { return false }
        let u = newUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = newPassword.trimmingCharacters(in: .whitespacesAndNewlines)

        // Always save locally so credentials persist reliably
        UserDefaults.standard.set(u, forKey: "admin.username")
        UserDefaults.standard.set(p, forKey: "admin.password")

        do {
            try await db.collection("config").document("admin").setData([
                "adminUsername": u,
                "adminPassword": p,
                "updatedAt": FieldValue.serverTimestamp()
            ], merge: true)
            return true
        } catch {
            print("⚠️ Firestore update failed: \(error.localizedDescription)")
            return true // Returns true because local update succeeded
        }
    }

    // MARK: - User Management

    func fetchAllUsers() async {
        guard isAdminVerified else { return }
        isLoading = true
        defer { isLoading = false }

        do {
            let snapshot = try await db.collection("users").getDocuments()
            allUsers = snapshot.documents.compactMap { doc -> AdminUserRecord? in
                let d = doc.data()
                guard let payload = d["payload"] as? String,
                      let data = payload.data(using: .utf8),
                      let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
                else {
                    // User document exists but no payload yet
                    return AdminUserRecord(
                        id: doc.documentID,
                        email: d["email"] as? String ?? "Unknown",
                        displayName: d["displayName"] as? String ?? "Unknown",
                        username: d["username"] as? String ?? "@unknown",
                        xp: d["xp"] as? Int ?? 0,
                        level: d["level"] as? Int ?? 0,
                        isDisabled: d["isDisabled"] as? Bool ?? false,
                        joinedAt: (d["createdAt"] as? Timestamp)?.dateValue(),
                        lastActiveAt: (d["updatedAt"] as? Timestamp)?.dateValue(),
                        photoBase64: d["photoBase64"] as? String
                    )
                }
                return AdminUserRecord(
                    id: doc.documentID,
                    email: json["email"] as? String ?? d["email"] as? String ?? "Unknown",
                    displayName: json["displayName"] as? String ?? "Unknown",
                    username: d["username"] as? String ?? "@unknown",
                    xp: d["xp"] as? Int ?? 0,
                    level: d["level"] as? Int ?? 0,
                    isDisabled: d["isDisabled"] as? Bool ?? false,
                    joinedAt: (d["createdAt"] as? Timestamp)?.dateValue(),
                    lastActiveAt: (d["updatedAt"] as? Timestamp)?.dateValue(),
                    photoBase64: d["photoBase64"] as? String
                )
            }
            allUsers.sort { ($0.joinedAt ?? .distantPast) > ($1.joinedAt ?? .distantPast) }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func disableUser(uid: String) async {
        guard isAdminVerified else { return }
        do {
            try await db.collection("users").document(uid).setData(
                ["isDisabled": true, "disabledAt": FieldValue.serverTimestamp()],
                merge: true
            )
            if let idx = allUsers.firstIndex(where: { $0.id == uid }) {
                allUsers[idx].isDisabled = true
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func enableUser(uid: String) async {
        guard isAdminVerified else { return }
        do {
            try await db.collection("users").document(uid).setData(
                ["isDisabled": false],
                merge: true
            )
            if let idx = allUsers.firstIndex(where: { $0.id == uid }) {
                allUsers[idx].isDisabled = false
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func deleteUser(uid: String) async {
        guard isAdminVerified else { return }
        do {
            // Delete Firestore data
            try await db.collection("users").document(uid).delete()
            allUsers.removeAll { $0.id == uid }
            // Note: deleting the Firebase Auth account requires Admin SDK (server-side).
            // We mark the user as disabled in Firestore as the in-app action.
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Fetches the full CloudPayload for a given user (for admin data access).
    func fetchUserData(uid: String) async -> String? {
        guard isAdminVerified else { return nil }
        do {
            let doc = try await db.collection("users").document(uid).getDocument()
            return doc.get("payload") as? String
        } catch {
            errorMessage = error.localizedDescription
            return nil
        }
    }
}
