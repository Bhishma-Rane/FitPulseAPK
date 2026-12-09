//
//  LoginView.swift
//  FitPulse
//
//  Redesigned "Welcome Back" screen with animated gradient hero, pulsing
//  rings, and a polished form below — still the same functional sign-in
//  form but far more visually appealing.
//

import SwiftUI

struct LoginView: View {
    @Environment(AuthManager.self) private var auth
    @Environment(AccountCacheManager.self) private var accountCache

    @State private var email = ""
    @State private var password = ""
    @State private var isSubmitting = false
    @State private var showSignUp = false
    @State private var showResetSent = false
    @State private var showAccountSwitcher = false
    @State private var animateHero = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {

                    // ── Hero Section ──────────────────────────────────────
                    ZStack {
                        LinearGradient(
                            colors: [Color(red: 1, green: 0.42, blue: 0.21), Color(red: 0.98, green: 0.79, blue: 0.28)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )

                        // Pulsing rings
                        Circle()
                            .fill(.white.opacity(0.08))
                            .frame(width: animateHero ? 260 : 200)
                            .animation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true), value: animateHero)
                        Circle()
                            .fill(.white.opacity(0.06))
                            .frame(width: animateHero ? 340 : 260)
                            .animation(.easeInOut(duration: 2.0).repeatForever(autoreverses: true).delay(0.4), value: animateHero)

                        VStack(spacing: 12) {
                            Image(systemName: "bolt.heart.fill")
                                .font(.system(size: 56, weight: .bold))
                                .foregroundStyle(.white)
                                .symbolEffect(.pulse)

                            Text("FitPulse")
                                .font(.system(size: 36, weight: .black, design: .rounded))
                                .foregroundStyle(.white)

                            Text("Welcome Back")
                                .font(.system(size: 18, weight: .medium, design: .rounded))
                                .foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                    // ── Cached accounts quick-switch ─────────────────────
                    if !accountCache.cachedAccounts.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("CONTINUE AS")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 28)

                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(accountCache.cachedAccounts.prefix(5)) { account in
                                        CachedAccountChip(account: account) {
                                            email = account.email
                                        }
                                    }
                                }
                                .padding(.horizontal, 24)
                            }
                        }
                        .padding(.top, 20)
                    }

                    // ── Sign-in form ──────────────────────────────────────
                    VStack(spacing: 14) {
                        VStack(spacing: 10) {
                            HStack {
                                Image(systemName: "envelope")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                TextField("Email", text: $email)
                                    .textContentType(.emailAddress)
                                    .keyboardType(.emailAddress)
                                    .textInputAutocapitalization(.never)
                                    .autocorrectionDisabled()
                            }
                            .padding(14)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))

                            HStack {
                                Image(systemName: "lock")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                SecureField("Password", text: $password)
                                    .textContentType(.password)
                            }
                            .padding(14)
                            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12))
                        }

                        if let error = auth.errorMessage {
                            HStack {
                                Image(systemName: "exclamationmark.circle.fill")
                                Text(error)
                            }
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if showResetSent {
                            HStack {
                                Image(systemName: "checkmark.circle.fill")
                                Text("Password reset email sent.")
                            }
                            .font(.footnote)
                            .foregroundStyle(.green)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            Task { await signIn() }
                        } label: {
                            Group {
                                if isSubmitting {
                                    ProgressView().tint(.white)
                                } else {
                                    Text("Sign In")
                                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 15)
                            .background(
                                LinearGradient(
                                    colors: [Color(red: 1, green: 0.42, blue: 0.21), Color(red: 0.98, green: 0.79, blue: 0.28)],
                                    startPoint: .leading, endPoint: .trailing
                                )
                            )
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                        .disabled(isSubmitting || email.isEmpty || password.isEmpty)

                        Button("Forgot password?") {
                            Task { showResetSent = await auth.sendPasswordReset(email: email) }
                        }
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .disabled(email.isEmpty)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 24)

                    Divider().padding(.vertical, 24).padding(.horizontal, 24)

                    Button {
                        showSignUp = true
                    } label: {
                        HStack(spacing: 6) {
                            Text("New to FitPulse?")
                                .foregroundStyle(.secondary)
                            Text("Create an account")
                                .fontWeight(.semibold)
                                .foregroundStyle(Color(red: 1, green: 0.42, blue: 0.21))
                        }
                        .font(.subheadline)
                    }
                    .padding(.bottom, 32)
                }
            }
            .background(Color(.systemBackground))
            .sheet(isPresented: $showSignUp) { SignUpView() }
            .onAppear { animateHero = true }
        }
    }

    private func signIn() async {
        isSubmitting = true
        defer { isSubmitting = false }
        _ = await auth.signIn(email: email, password: password)
    }
}

// MARK: - Cached Account Chip

private struct CachedAccountChip: View {
    let account: CachedAccount
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Group {
                    if let data = account.photoData, let img = UIImage(data: data) {
                        Image(uiImage: img)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Circle()
                            .fill(Color.accentColor.gradient)
                            .overlay(
                                Text(account.displayName.prefix(1).uppercased())
                                    .font(.headline.bold())
                                    .foregroundStyle(.white)
                            )
                    }
                }
                .frame(width: 52, height: 52)
                .clipShape(Circle())
                .overlay(Circle().stroke(Color.accentColor, lineWidth: 2))

                Text(account.displayName.isEmpty ? account.email.components(separatedBy: "@").first ?? "" : account.displayName)
                    .font(.caption.weight(.medium))
                    .lineLimit(1)
                    .frame(maxWidth: 64)
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 4)
        }
        .buttonStyle(.plain)
    }
}
