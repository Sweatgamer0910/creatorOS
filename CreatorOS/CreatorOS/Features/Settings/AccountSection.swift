//
//  AccountSection.swift
//  CreatorOS
//
//  The account in Settings, as in Apple's Settings:
//  - Settings' first row: the photo, name and email from GET /me, or Sign In.
//  - The Account screen: the YouTube connection (`youtubeConnected`), the
//    profile on the web, Sign Out and Delete Account.
//  - Signed out: "Delete Data on This iPhone", and a link to delete an
//    account on the web.
//
//  Apple requires account deletion to be reachable in the app: profile
//  button › account row › Delete Account, three taps. Connecting YouTube
//  happens on creatoros.onl in Safari (Google doesn't allow its sign-in in
//  an app's web view); the app says so before leaving and reads GET /me
//  again on the way back.
//

import SwiftUI

// MARK: - Settings' first row

/// The photo, name and email, opening the Account screen.
struct AccountRow: View {
    let profile: AccountProfile?

    var body: some View {
        HStack(spacing: Theme.Space.md) {
            ProfilePhoto(profile: profile, size: Theme.Size.avatar)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(profile?.name ?? "Your Account")
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.text)
                Text(profile?.email ?? "CreatorOS account")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Shows your account, YouTube connection, Sign Out and Delete Account")
    }
}

/// Signed out: the same place, offering Sign In.
struct SignedOutRow: View {
    var body: some View {
        HStack(spacing: Theme.Space.md) {
            ProfilePhoto(profile: nil, size: Theme.Size.avatar)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Sign In")
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.text)
                Text("Sync your work with creatoros.onl.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

/// The account's photo, its initials when there's no photo, or a person
/// symbol when signed out.
struct ProfilePhoto: View {
    let profile: AccountProfile?
    @ScaledMetric private var size: CGFloat

    init(profile: AccountProfile?, size: CGFloat) {
        self.profile = profile
        _size = ScaledMetric(wrappedValue: size, relativeTo: .title2)
    }

    var body: some View {
        Group {
            if let url = profile?.imageURL {
                AsyncImage(url: url) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        placeholder
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var placeholder: some View {
        let initials = profile?.initials ?? ""
        ZStack {
            Circle().fill(Theme.Palette.surfaceRaised)
            if initials.isEmpty {
                Image(systemName: "person.fill")
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.textMuted)
            } else {
                Text(initials)
                    .font(Theme.Font.h2)
                    .foregroundStyle(Theme.Palette.text)
            }
        }
    }
}

// MARK: - Account screen

struct AccountView: View {
    /// Previews pass one; the app reads the session's.
    var previewProfile: AccountProfile?

    private let session = AuthSession.shared
    @State private var isConfirmingSafari = false
    @State private var isConfirmingSignOut = false
    @State private var isConfirmingDelete = false
    @State private var isWorking = false
    @State private var errorMessage: String?
    @Environment(\.openURL) private var openURL

    private var profile: AccountProfile? { previewProfile ?? session.profile }

    var body: some View {
        List {
            Section {
                VStack(spacing: Theme.Space.sm) {
                    ProfilePhoto(profile: profile, size: Theme.Size.avatarLarge)
                    Text(profile?.name ?? "Your Account")
                        .font(Theme.Font.h2)
                        .foregroundStyle(Theme.Palette.text)
                    if let email = profile?.email {
                        Text(email)
                            .font(Theme.Font.body)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                }
                .frame(maxWidth: .infinity)
                .multilineTextAlignment(.center)
                .listRowBackground(Color.clear)
                .accessibilityElement(children: .combine)
            }
            youTubeSection
            Section {
                NavigationLink(value: SettingsRoute.profileOnWeb) {
                    Label("Name and Photo", systemImage: "person.crop.circle")
                }
            } footer: {
                Text("Edited on creatoros.onl.")
            }
            Section {
                Button("Sign Out") { isConfirmingSignOut = true }
                    .foregroundStyle(Theme.Palette.text)
                    .confirmationDialog("Sign out of CreatorOS?", isPresented: $isConfirmingSignOut, titleVisibility: .visible) {
                        Button("Sign Out", role: .destructive, action: signOut)
                    } message: {
                        Text("Your account's copy on this iPhone is removed, including changes that haven't synced yet. What you made before signing in stays here.")
                    }
            }
            Section {
                Button(role: .destructive) {
                    isConfirmingDelete = true
                } label: {
                    HStack {
                        Text("Delete Account")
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
            } footer: {
                Text("Deletes your workspace for good.")
            }
        }
        .scrollContentBackground(.hidden)
        .labelStyle(.quietIcon)
        .disabled(isWorking)
        .navigationTitle("Account")
        .navigationBarTitleDisplayMode(.inline)
        .task { await session.refreshProfile() }
        .alert("Couldn't delete your account", isPresented: isShowingError, presenting: errorMessage) { _ in
            Button("OK", role: .cancel) {}
        } message: { message in
            Text(message)
        }
    }

    private var youTubeSection: some View {
        Section {
            LabeledContent("YouTube", value: youTubeStatus)
            Button(profile?.youtubeConnected == true ? "Manage on creatoros.onl" : "Connect on creatoros.onl") {
                isConfirmingSafari = true
            }
            .confirmationDialog("Open creatoros.onl in Safari?", isPresented: $isConfirmingSafari, titleVisibility: .visible) {
                Button("Open Safari") { openURL(AppConfig.settingsURL) }
            } message: {
                Text("YouTube's sign-in only works in Safari. Come back to CreatorOS when you're done; this screen and Home update on their own.")
            }
            .accessibilityHint("Leaves the app for Safari")
        } footer: {
            Text("YouTube's sign-in only works in Safari.")
        }
    }

    private var youTubeStatus: String {
        switch profile?.youtubeConnected {
        case true?: "Connected"
        case false?: "Not Connected"
        case nil: "Unknown"
        }
    }

    private var isShowingError: Binding<Bool> {
        Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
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

// MARK: - Signed out: this iPhone's data

/// Signed out there's no account to delete here. What's on this iPhone can
/// be deleted; an account is deleted on the web.
struct DeviceDataSection: View {
    @State private var isConfirming = false
    @State private var isWorking = false
    private let session = AuthSession.shared

    var body: some View {
        Section {
            Button(role: .destructive) {
                isConfirming = true
            } label: {
                HStack {
                    Text("Delete Data on This iPhone")
                    if isWorking {
                        Spacer()
                        ProgressView()
                    }
                }
            }
            .foregroundStyle(Theme.Palette.danger)
            .disabled(isWorking)
            .confirmationDialog("Delete everything on this iPhone?", isPresented: $isConfirming, titleVisibility: .visible) {
                Button("Delete Data on This iPhone", role: .destructive, action: deleteData)
            } message: {
                Text("Every idea, script, room, take and Channel Memory note you made while signed out is deleted from this iPhone. The sample videos come back. It can't be undone.")
            }
            Link(destination: AppConfig.settingsURL) {
                Label("Delete an Account on the Web", systemImage: "arrow.up.right.square")
            }
            .foregroundStyle(Theme.Palette.text)
            .accessibilityHint("Opens creatoros.onl in Safari")
        } footer: {
            Text("Your account, if you have one, is deleted on the web.")
        }
    }

    private func deleteData() {
        isWorking = true
        Task {
            await session.deleteDeviceData()
            Haptics.success()
            isWorking = false
        }
    }
}

#Preview("Account") {
    NavigationStack {
        AccountView(previewProfile: AccountProfile(
            name: "Sam Rivera", email: "sam@example.com", imageURL: nil, youtubeConnected: false
        ))
    }
    .preferredColorScheme(.dark)
}

#Preview("Account row") {
    List {
        AccountRow(profile: AccountProfile(name: "Sam Rivera", email: "sam@example.com", imageURL: nil, youtubeConnected: true))
        SignedOutRow()
        DeviceDataSection()
    }
    .scrollContentBackground(.hidden)
    .labelStyle(.quietIcon)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
