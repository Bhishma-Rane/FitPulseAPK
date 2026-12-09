//
//  AdminView.swift
//  FitPulse
//
//  Admin panel gated by Firestore-stored credentials:
//  - View all user accounts
//  - Enable / disable accounts
//  - Inspect full account data (workouts, meals, profile)
//  - Delete accounts
//  - Change admin credentials stored in Firestore
//

import SwiftUI

struct AdminView: View {
    @Environment(AdminService.self) private var adminService
    @Environment(AuthManager.self) private var auth

    @State private var username = ""
    @State private var password = ""
    @State private var isVerifying = false
    @State private var loginError: String?

    @State private var searchQuery = ""
    @State private var selectedUserForData: AdminUserRecord?
    @State private var rawPayloadData: String?
    @State private var userToDelete: AdminUserRecord?
    @State private var showDeleteConfirm = false
    @State private var showChangeCreds = false

    var body: some View {
        Group {
            if adminService.isAdminVerified {
                adminDashboard
            } else {
                adminLoginGate
            }
        }
        .navigationTitle("Admin Console")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if adminService.isAdminVerified {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Lock") {
                        adminService.lock()
                        password = ""
                    }
                }
            }
        }
    }

    // MARK: - Admin Login Gate

    private var adminLoginGate: some View {
        VStack(spacing: 24) {
            Spacer()

            VStack(spacing: 12) {
                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 60))
                    .foregroundStyle(Color.accentColor)

                Text("FitPulse Admin")
                    .font(.title.bold())

                Text("Enter administrator credentials stored in Firestore to manage all user accounts.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }

            VStack(spacing: 12) {
                TextField("Admin Username", text: $username)
                    .textFieldStyle(.roundedBorder)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                SecureField("Admin Password", text: $password)
                    .textFieldStyle(.roundedBorder)
            }
            .padding(.horizontal, 32)

            if let error = loginError {
                Text(error)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }

            Button {
                Task { await verifyAdmin() }
            } label: {
                if isVerifying {
                    ProgressView().tint(.white).frame(maxWidth: .infinity)
                } else {
                    Text("Unlock Admin Console")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .padding(.horizontal, 32)
            .disabled(isVerifying || username.isEmpty || password.isEmpty)

            Spacer()
        }
    }

    // MARK: - Admin Dashboard

    private var adminDashboard: some View {
        List {
            // Stats Section
            Section("Overview") {
                HStack {
                    VStack(alignment: .leading) {
                        Text("\(adminService.allUsers.count)")
                            .font(.title2.bold())
                        Text("Total Users")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .center) {
                        Text("\(adminService.allUsers.filter { !$0.isDisabled }.count)")
                            .font(.title2.bold())
                            .foregroundStyle(.green)
                        Text("Active")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("\(adminService.allUsers.filter { $0.isDisabled }.count)")
                            .font(.title2.bold())
                            .foregroundStyle(.red)
                        Text("Disabled")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Button {
                    showChangeCreds = true
                } label: {
                    Label("Change Admin Credentials", systemImage: "key.fill")
                }
            }

            // User List Section
            Section("All Accounts") {
                if filteredUsers.isEmpty {
                    Text("No users found.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(filteredUsers) { user in
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top) {
                                VStack(alignment: .leading, spacing: 2) {
                                    HStack {
                                        Text(user.displayName)
                                            .font(.headline)
                                        if user.isDisabled {
                                            Text("DISABLED")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(Color.red.opacity(0.15))
                                                .foregroundStyle(.red)
                                                .clipShape(Capsule())
                                        } else {
                                            Text("ACTIVE")
                                                .font(.caption2.bold())
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 1)
                                                .background(Color.green.opacity(0.15))
                                                .foregroundStyle(.green)
                                                .clipShape(Capsule())
                                        }
                                    }

                                    Text(user.username)
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)

                                    Text(user.email)
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text("\(user.xp) XP")
                                        .font(.caption.bold())
                                        .foregroundStyle(Color.accentColor)
                                    Text("Lvl \(user.level)")
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                }
                            }

                            // Admin Actions Row
                            HStack(spacing: 12) {
                                Button {
                                    Task { await inspectUser(user) }
                                } label: {
                                    Label("Inspect", systemImage: "doc.text.magnifyingglass")
                                        .font(.caption.bold())
                                }
                                .buttonStyle(.bordered)

                                if user.isDisabled {
                                    Button {
                                        Task { await adminService.enableUser(uid: user.id) }
                                    } label: {
                                        Label("Enable", systemImage: "checkmark.circle")
                                            .font(.caption.bold())
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.green)
                                } else {
                                    Button {
                                        Task { await adminService.disableUser(uid: user.id) }
                                    } label: {
                                        Label("Disable", systemImage: "nosign")
                                            .font(.caption.bold())
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(.orange)
                                }

                                Spacer()

                                Button(role: .destructive) {
                                    userToDelete = user
                                    showDeleteConfirm = true
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }
        }
        .searchable(text: $searchQuery, prompt: "Search by name, handle, or email")
        .refreshable {
            await adminService.fetchAllUsers()
        }
        .sheet(item: $selectedUserForData) { user in
            UserDataInspectSheet(user: user, rawJSON: rawPayloadData ?? "No payload data recorded.")
        }
        .sheet(isPresented: $showChangeCreds) {
            ChangeAdminCredentialsSheet()
        }
        .confirmationDialog(
            "Delete Account?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible,
            presenting: userToDelete
        ) { user in
            Button("Delete \(user.displayName)", role: .destructive) {
                Task { await adminService.deleteUser(uid: user.id) }
            }
        } message: { user in
            Text("This will permanently remove \(user.displayName)'s (\(user.email)) Firestore data. This cannot be undone.")
        }
    }

    private var filteredUsers: [AdminUserRecord] {
        if searchQuery.isEmpty { return adminService.allUsers }
        let q = searchQuery.lowercased()
        return adminService.allUsers.filter {
            $0.displayName.lowercased().contains(q) ||
            $0.username.lowercased().contains(q) ||
            $0.email.lowercased().contains(q)
        }
    }

    private func verifyAdmin() async {
        isVerifying = true
        loginError = nil
        defer { isVerifying = false }

        let success = await adminService.verifyCredentials(username: username, password: password)
        if success {
            await adminService.fetchAllUsers()
        } else {
            loginError = adminService.errorMessage ?? "Invalid administrator username or password."
        }
    }

    private func inspectUser(_ user: AdminUserRecord) async {
        rawPayloadData = await adminService.fetchUserData(uid: user.id)
        selectedUserForData = user
    }
}

// MARK: - Inspect User Data Sheet

private struct UserDataInspectSheet: View {
    let user: AdminUserRecord
    let rawJSON: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.displayName)
                            .font(.title2.bold())
                        Text(user.email)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("UID: \(user.id)")
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                    }

                    Divider()

                    Text("RAW FIRESTORE PAYLOAD")
                        .font(.caption.bold())
                        .foregroundStyle(.secondary)

                    Text(rawJSON)
                        .font(.system(.caption, design: .monospaced))
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
                .padding()
            }
            .navigationTitle("Account Inspection")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

// MARK: - Change Admin Credentials Sheet

private struct ChangeAdminCredentialsSheet: View {
    @Environment(AdminService.self) private var adminService
    @Environment(\.dismiss) private var dismiss

    @State private var newUsername = ""
    @State private var newPassword = ""
    @State private var confirmPassword = ""
    @State private var isSaving = false
    @State private var message: String?
    @State private var isSuccess = false

    var body: some View {
        NavigationStack {
            Form {
                Section("New Admin Credentials") {
                    TextField("New Username", text: $newUsername)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()

                    SecureField("New Password", text: $newPassword)
                    SecureField("Confirm Password", text: $confirmPassword)
                }

                if let message {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(isSuccess ? .green : .red)
                    }
                }

                Section {
                    Button {
                        Task { await save() }
                    } label: {
                        if isSaving {
                            ProgressView().frame(maxWidth: .infinity)
                        } else {
                            Text("Update Credentials in Firestore")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(newUsername.isEmpty || newPassword.isEmpty || newPassword != confirmPassword || isSaving)
                }
            }
            .navigationTitle("Admin Credentials")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        message = nil
        defer { isSaving = false }

        let success = await adminService.updateCredentials(
            newUsername: newUsername,
            newPassword: newPassword
        )
        isSuccess = success
        if success {
            message = "Admin credentials updated successfully!"
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                dismiss()
            }
        } else {
            message = adminService.errorMessage ?? "Failed to update credentials."
        }
    }
}
