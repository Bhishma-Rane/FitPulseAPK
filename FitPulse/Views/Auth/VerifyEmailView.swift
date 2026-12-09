//
//  VerifyEmailView.swift
//  WorkoutTracker
//
//  Shown after sign-up (and on every launch until confirmed) so the account
//  actually owns the email address before syncing data to it. Firebase sent
//  the verification link automatically when the account was created; this
//  screen just waits for it and offers to resend / re-check.
//

import SwiftUI

struct VerifyEmailView: View {
    @Environment(AuthManager.self) private var auth

    @State private var isChecking = false
    @State private var isResending = false
    @State private var resendConfirmation = false

    var body: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "envelope.badge")
                .font(.system(size: 52))
                .foregroundStyle(Color.accentColor)

            VStack(spacing: 8) {
                Text("Verify Your Email")
                    .font(.title2.bold())
                Text("We sent a verification link to \(auth.currentUserEmail ?? "your email"). Tap it, then come back here.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            if let error = auth.errorMessage {
                Text(error).font(.footnote).foregroundStyle(.red)
            }
            if resendConfirmation {
                Text("Verification email sent again.").font(.footnote).foregroundStyle(.green)
            }

            VStack(spacing: 12) {
                Button {
                    Task {
                        isChecking = true
                        await auth.refreshEmailVerificationStatus()
                        isChecking = false
                    }
                } label: {
                    if isChecking {
                        ProgressView().frame(maxWidth: .infinity)
                    } else {
                        Text("I've Verified My Email").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(isChecking)

                Button {
                    Task {
                        isResending = true
                        resendConfirmation = await auth.resendVerificationEmail()
                        isResending = false
                    }
                } label: {
                    if isResending {
                        ProgressView()
                    } else {
                        Text("Resend Email")
                    }
                }
                .disabled(isResending)
            }
            .padding(.horizontal, 32)

            Spacer()

            Button("Sign Out", role: .destructive) {
                auth.signOut()
            }
            .font(.footnote)
        }
        .padding()
    }
}
