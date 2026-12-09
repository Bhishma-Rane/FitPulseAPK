//
//  SignUpView.swift
//  WorkoutTracker
//

import SwiftUI

struct SignUpView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(WorkoutStore.self) private var workoutStore
    @Environment(NutritionStore.self) private var nutritionStore
    @Environment(ProfileStore.self) private var profileStore
    @Environment(ChatStore.self) private var chatStore
    @Environment(CloudSyncManager.self) private var cloudSync
    @Environment(XPManager.self) private var xpManager
    @Environment(\.dismiss) private var dismiss

    @State private var displayName = ""
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""
    @State private var isSubmitting = false

    private var passwordsMatch: Bool { password == confirmPassword && password.count >= 6 }

    var body: some View {
        NavigationStack {
            Form {
                Section("Your Info") {
                    TextField("Name", text: $displayName)
                }
                Section("Account") {
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Password (min 6 characters)", text: $password)
                        .textContentType(.newPassword)
                    SecureField("Confirm Password", text: $confirmPassword)
                        .textContentType(.newPassword)
                }
                if let error = auth.errorMessage {
                    Section {
                        Text(error).foregroundStyle(.red).font(.footnote)
                    }
                }
            }
            .navigationTitle("Sign Up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await signUp() }
                    } label: {
                        if isSubmitting { ProgressView() } else { Text("Create") }
                    }
                    .disabled(isSubmitting || email.isEmpty || !passwordsMatch)
                }
            }
        }
    }

    private func signUp() async {
        isSubmitting = true
        defer { isSubmitting = false }
        let success = await auth.signUp(email: email, password: password)
        guard success, let uid = auth.currentUserId else { return }
        profileStore.displayName = displayName
        await cloudSync.push(
            uid: uid,
            workoutStore: workoutStore,
            nutritionStore: nutritionStore,
            profileStore: profileStore,
            chatStore: chatStore,
            xpManager: xpManager
        )
        dismiss()
    }
}
