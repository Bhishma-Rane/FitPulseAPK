//
//  AccountSwitcherView.swift
//  FitPulse
//
//  Lets the user switch between accounts previously used on this device,
//  or add and sign into a new account.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct AccountSwitcherView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(AccountCacheManager.self) private var accountCache
    @Environment(\.dismiss) private var dismiss

    @State private var selectedAccount: CachedAccount?
    @State private var password = ""
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    @State private var showPasswordPrompt = false
    @State private var showAddNewAccount = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(accountCache.cachedAccounts) { account in
                        HStack(spacing: 14) {
                            // Avatar
                            if let data = account.photoData, let uiImage = UIImage(data: data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 44, height: 44)
                                    .clipShape(Circle())
                            } else {
                                Circle()
                                    .fill(Color.accentColor.gradient)
                                    .frame(width: 44, height: 44)
                                    .overlay(
                                        Text(account.displayName.prefix(1).uppercased())
                                            .font(.headline.bold())
                                            .foregroundStyle(.white)
                                    )
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                HStack {
                                    Text(account.displayName.isEmpty ? "Account" : account.displayName)
                                        .font(.headline)
                                    if account.id == auth.currentUserId {
                                        Text("Active")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.15))
                                            .foregroundStyle(.green)
                                            .clipShape(Capsule())
                                    }
                                }
                                Text(account.username)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text(account.email)
                                    .font(.caption)
                                    .foregroundStyle(.tertiary)
                            }

                            Spacer()

                            if account.id != auth.currentUserId {
                                Button("Switch") {
                                    selectedAccount = account
                                    password = ""
                                    errorMessage = nil
                                    showPasswordPrompt = true
                                }
                                .buttonStyle(.bordered)
                                .font(.caption.bold())
                            }
                        }
                        .padding(.vertical, 4)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if account.id != auth.currentUserId {
                                Button(role: .destructive) {
                                    accountCache.remove(uid: account.id)
                                } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                        }
                    }
                } header: {
                    Text("Accounts on this device")
                } footer: {
                    Text("Swipe left on an inactive account to remove it from the device list.")
                }

                Section {
                    Button {
                        showAddNewAccount = true
                    } label: {
                        Label("Add Another Account", systemImage: "person.crop.circle.badge.plus")
                            .font(.body.weight(.medium))
                    }
                }
            }
            .navigationTitle("Switch Account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .alert("Switch to \(selectedAccount?.displayName ?? "Account")", isPresented: $showPasswordPrompt) {
                SecureField("Enter Password", text: $password)
                Button("Sign In") {
                    Task { await performSwitch() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                if let email = selectedAccount?.email {
                    Text("Enter password for \(email)")
                }
            }
            .sheet(isPresented: $showAddNewAccount) {
                NavigationStack {
                    LoginView()
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Cancel") { showAddNewAccount = false }
                            }
                        }
                }
            }
        }
    }

    private func performSwitch() async {
        guard let account = selectedAccount else { return }
        isSubmitting = true
        defer { isSubmitting = false }

        auth.signOut()
        let success = await auth.signIn(email: account.email, password: password)
        if success {
            dismiss()
        } else {
            errorMessage = auth.errorMessage
        }
    }
}
