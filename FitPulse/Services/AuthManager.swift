//
//  AuthManager.swift
//  FitPulse
//
//  Wraps Firebase Auth (email/password). Now also checks the Firestore
//  `isDisabled` flag on sign-in so an admin-disabled account gets signed
//  out immediately with a clear error message.
//

import Foundation
import Observation
import FirebaseAuth
import FirebaseCore
import FirebaseFirestore

@Observable
final class AuthManager {

    private(set) var currentUserId: String?
    private(set) var currentUserEmail: String?
    private(set) var isEmailVerified: Bool = false
    private(set) var isLoading = true
    var errorMessage: String?

    private var handle: AuthStateDidChangeListenerHandle?
    private var db: Firestore { Firestore.firestore() }

    init() {
        handle = Auth.auth().addStateDidChangeListener { [weak self] _, user in
            self?.currentUserId = user?.uid
            self?.currentUserEmail = user?.email
            self?.isEmailVerified = user?.isEmailVerified ?? false
            self?.isLoading = false
        }
    }

    deinit {
        if let handle { Auth.auth().removeStateDidChangeListener(handle) }
    }

    var isSignedIn: Bool { currentUserId != nil }

    @MainActor
    func signUp(email: String, password: String) async -> Bool {
        errorMessage = nil
        do {
            try await Auth.auth().createUser(withEmail: email, password: password)
            try? await Auth.auth().currentUser?.sendEmailVerification()
            return true
        } catch {
            let nsError = error as NSError
            print("🚨 Auth error code: \(nsError.code)")
            errorMessage = error.localizedDescription
            return false
        }
    }

    @MainActor
    func signIn(email: String, password: String) async -> Bool {
        errorMessage = nil
        do {
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            let uid = result.user.uid

            // Check if the account has been disabled by an admin
            let doc = try? await db.collection("users").document(uid).getDocument()
            if doc?.get("isDisabled") as? Bool == true {
                try? Auth.auth().signOut()
                errorMessage = "This account has been disabled. Please contact support."
                return false
            }

            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    func signOut() {
        try? Auth.auth().signOut()
    }

    @MainActor
    func sendPasswordReset(email: String) async -> Bool {
        errorMessage = nil
        do {
            try await Auth.auth().sendPasswordReset(withEmail: email)
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    @MainActor
    @discardableResult
    func resendVerificationEmail() async -> Bool {
        errorMessage = nil
        do {
            try await Auth.auth().currentUser?.sendEmailVerification()
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    @MainActor
    func refreshEmailVerificationStatus() async {
        do {
            try await Auth.auth().currentUser?.reload()
            isEmailVerified = Auth.auth().currentUser?.isEmailVerified ?? false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
