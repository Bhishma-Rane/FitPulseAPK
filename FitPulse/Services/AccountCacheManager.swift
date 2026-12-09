//
//  AccountCacheManager.swift
//  FitPulse
//
//  Maintains a device-local list of accounts that have been signed into on
//  this device. Used by the Account Switcher to show available accounts
//  without requiring a fresh sign-in every time.
//
//  Stored globally (not per-UID) in UserDefaults — this is intentional, since
//  the whole point is to remember accounts across sign-ins.
//

import Foundation
import Observation

@Observable
final class AccountCacheManager {

    private(set) var cachedAccounts: [CachedAccount] = []

    private let key = "cachedAccounts"

    init() { load() }

    // MARK: - Load / Save

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([CachedAccount].self, from: data)
        else { return }
        cachedAccounts = decoded.sorted { $0.lastSignedInAt > $1.lastSignedInAt }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(cachedAccounts) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    // MARK: - Managing accounts

    /// Adds or updates an account in the cache (called on each successful sign-in).
    func upsert(_ account: CachedAccount) {
        if let idx = cachedAccounts.firstIndex(where: { $0.id == account.id }) {
            cachedAccounts[idx] = account
        } else {
            cachedAccounts.insert(account, at: 0)
        }
        save()
    }

    /// Updates the display name and photo for an already-cached account.
    func update(uid: String, displayName: String? = nil, username: String? = nil, photoData: Data? = nil) {
        guard let idx = cachedAccounts.firstIndex(where: { $0.id == uid }) else { return }
        if let name = displayName { cachedAccounts[idx].displayName = name }
        if let handle = username { cachedAccounts[idx].username = handle }
        if let photo = photoData { cachedAccounts[idx].photoData = photo }
        save()
    }

    /// Removes an account from the cache (e.g. user deleted their account).
    func remove(uid: String) {
        cachedAccounts.removeAll { $0.id == uid }
        save()
    }

    func account(for uid: String) -> CachedAccount? {
        cachedAccounts.first { $0.id == uid }
    }
}
