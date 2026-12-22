//
//  AccountSection.swift
//  CreatorOS
//
//  Settings > Account: native sign-in, sign out and account deletion, plus
//  the website's profile page (YouTube connection lives there for now).
//
//  Apple requires account deletion to be reachable in the app. Signed in
//  natively, it's done here; otherwise the row opens the website's
//  settings page, which has the same delete button.
//

import SwiftUI

struct AccountSection: View {
    /// Opens the website's account page (pushed by SettingsView).
    let showWebAccount: () -> Void

    private let session = AuthSession.shared
    @State private var isShowingSignIn = false
    @State private var isConfirmingSignOut = false
    @State private var isConfirmingDelete = false
    @State private var isWorking = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            if session.isSignedIn {
                Label("Signed in to CreatorOS", systemImage: "checkmark.seal")
                    .foregroundStyle(Theme.Palette.text)
            } else {
                Button {
                    isShowingSignIn = true
                } label: {
                    Label("Sign In", systemImage: "person.crop.circle.badge.checkmark")
                }
            }
            Button(action: showWebAccount) {
                Label("Profile and YouTube", systemImage: "person.crop.circle")
            }
            .foregroundStyle(Theme.Palette.text)
            if session.isSignedIn {
                Button {
                    isConfirmingSignOut = true
                } label: {
                    Label("Sign Out", systemImage: "rectangle.portrait.and.arrow.right")
                }
                .foregroundStyle(Theme.Palette.text)
                .confirmationDialog("Sign out of CreatorOS?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                    Button("Sign Out", role: .destructive, action: signOut)
                } message: {
                    Text("Your account's copy on this iPhone is removed, including changes that haven't synced yet. What you made before signing in stays here.")
                }
            }
            deleteButton
        } header: {
            Text("Account")
        } footer: {
            Text(footer)
        }
        .disabled(isWorking)
        .signInSheet(isPresented: $isShowingSignIn)
        .alert("Couldn't delete your account", isPresented: isShowingError, presenting: errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private var deleteButton: some View {
        Button(role: .destructive) {
            if session.isSignedIn {
                isConfirmingDelete = true
            } else {
                showWebAccount()
            }
        } label: {
            HStack {
                Label("Delete Account", systemImage: "trash")
                if isWorking {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .foregroundStyle(Theme.Palette.danger)
        .confirmationDialog("Delete your CreatorOS account?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Delete Account", role: .destructive, action: deleteAccount)
        } message: {
            Text("This permanently deletes your workspace: every idea, script, series and pipeline item, and disconnects YouTube. It can't be undone.")
        }
    }

    private var footer: String {
        session.isSignedIn
            ? "Signing out here doesn't sign out the website tabs. Use Profile and YouTube for that."
            : "Sign in so native screens show your real account. Without signing in, Delete Account opens the website, where you can delete it."
    }

    private var isShowingError: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func signOut() {
        isWorking = true
        Task {
            await session.signOut()
            Haptics.success()
            isWorking = false
        }
    }

    private func deleteAccount() {
        isWorking = true
        Task {
            do {
                try await session.deleteAccount()
                Haptics.success()
            } catch {
                errorMessage = (error as? LocalizedError)?.errorDescription
                    ?? "Something went wrong. Your account wasn't deleted. Try again."
                Haptics.error()
            }
            isWorking = false
        }
    }
}

#Preview {
    NavigationStack {
        List {
            AccountSection(showWebAccount: {})
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}
