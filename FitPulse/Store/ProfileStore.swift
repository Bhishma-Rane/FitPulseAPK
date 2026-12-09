//
//  ProfileStore.swift
//  FitPulse
//
//  The user's display name and profile picture. Per-account: photo path and
//  UserDefaults keys are keyed by UID, so each account has its own data.
//  Profile photos are stored locally on disk (not Firebase Storage).
//  A compressed Base64 thumbnail is synced via Firestore (see CloudSyncManager).
//

import Foundation
import Observation
#if canImport(UIKit)
import UIKit
#endif

@Observable
final class ProfileStore {

    var displayName: String {
        didSet {
            if let uid { UserDefaults.standard.set(displayName, forKey: nameKey(uid)) }
        }
    }

    /// Local cache of the profile photo (stored on disk per-UID).
    private(set) var photoData: Data?

    private var uid: String?

    // MARK: - Init (loads nothing until switchAccount is called)

    init() {
        displayName = ""
    }

    // MARK: - Account switching

    /// Call this whenever the signed-in UID changes.
    func switchAccount(to newUID: String) {
        uid = newUID
        let defaults = UserDefaults.standard
        displayName = defaults.string(forKey: nameKey(newUID)) ?? ""
        photoData = try? Data(contentsOf: photoURL(newUID))
    }

    func reset() {
        uid = nil
        displayName = ""
        photoData = nil
    }

    // MARK: - Photo management

    /// Saves a new profile picture locally.
    func setPhotoData(_ data: Data) {
        photoData = data
        guard let uid else { return }
        try? data.write(to: photoURL(uid), options: .atomic)
    }

    func clearPhoto() {
        photoData = nil
        guard let uid else { return }
        try? FileManager.default.removeItem(at: photoURL(uid))
    }

    // MARK: - Display helpers

    var initials: String {
        let parts = displayName.split(separator: " ")
        let letters = parts.prefix(2).compactMap { $0.first }
        return letters.isEmpty ? "?" : String(letters).uppercased()
    }

    // MARK: - Private helpers

    private func nameKey(_ uid: String) -> String { "profileDisplayName-\(uid)" }

    private func photoURL(_ uid: String) -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("profilePhoto-\(uid).jpg")
    }
}
