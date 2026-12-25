//
//  SettingsView.swift
//  CreatorOS
//
//  Native settings, opened from the profile button on every tab, laid out
//  like Apple's own Settings:
//  - the account first: photo, name and email from GET /me, opening the
//    Account screen (YouTube, Sign Out, Delete Account); signed out, Sign In;
//  - then Channel Memory, Notifications, Break and App Lock;
//  - then About (version, privacy policy, support, Diagnostics);
//  - signed out, deleting this iPhone's data, and a link to delete an
//    account on the web.
//  Footers are one line; longer explanations live on each row's screen.
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppLock.enabledKey) private var isAppLockEnabled = false
    @AppStorage(FeatureFlags.privateCloudComputeKey) private var usesPrivateCloud = false
    @AppStorage(FeatureFlags.askAboutThisKey) private var asksAboutThis = false
    @AppStorage(Reminders.enabledKey) private var usesReminders = false
    @State private var method = AppLock.currentMethod()
    @State private var isConfirmingChange = false
    @State private var isShowingSignIn = false
    @State private var path: [SettingsRoute] = []
    @Environment(\.dismiss) private var dismiss
    private let session = AuthSession.shared
    private let breakMode = BreakMode.shared

    var body: some View {
        NavigationStack(path: $path) {
            List {
                accountSection
                Section {
                    NavigationLink(value: SettingsRoute.channelMemory) {
                        Label("Channel Memory", systemImage: "brain")
                    }
                    NavigationLink(value: SettingsRoute.notifications) {
                        LabeledContent {
                            Text(usesReminders ? "On" : "Off")
                        } label: {
                            Label("Notifications", systemImage: "bell.badge")
                                .labelStyle(.quietIcon)
                        }
                    }
                    NavigationLink(value: SettingsRoute.takeABreak) {
                        LabeledContent {
                            Text(breakMode.until.map { "Until \(BreakMode.label(for: BreakMode.lastDay(before: $0)))" } ?? "Off")
                        } label: {
                            Label("Break", systemImage: "moon.zzz")
                                .labelStyle(.quietIcon)
                        }
                    }
                }
                appLockSection
                // Only experimental features live in Labs.
                labsSection
                Section {
                    NavigationLink(value: SettingsRoute.about) {
                        Label("About", systemImage: "info.circle")
                    }
                }
                if !session.isSignedIn {
                    DeviceDataSection()
                }
            }
            .scrollContentBackground(.hidden)
            .labelStyle(.quietIcon)
            .studioSheet(.full)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: SettingsRoute.self) { route in
                switch route {
                case .account: AccountView()
                case .profileOnWeb:
                    OwnedWebPageView(url: AppConfig.settingsURL)
                        .navigationTitle("Profile")
                        .navigationBarTitleDisplayMode(.inline)
                case .channelMemory: ChannelMemoryView()
                case .notifications: NotificationsSettingsView()
                case .takeABreak: BreakSettingsView()
                case .about: AboutView()
                case .diagnostics: DiagnosticsView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .signInSheet(isPresented: $isShowingSignIn)
            .onChange(of: session.isSignedIn) { _, isSignedIn in
                // Signed out or deleted from the Account screen: back to
                // the top, where Sign In now is.
                if !isSignedIn { path.removeAll() }
            }
            .task { await session.refreshProfile() }
        }
    }

    // MARK: Account

    @ViewBuilder
    private var accountSection: some View {
        Section {
            if session.isSignedIn {
                NavigationLink(value: SettingsRoute.account) {
                    AccountRow(profile: session.profile)
                }
            } else {
                Button {
                    isShowingSignIn = true
                } label: {
                    SignedOutRow()
                }
                .foregroundStyle(Theme.Palette.text)
            }
        }
    }

    // MARK: App Lock

    private var appLockSection: some View {
        Section {
            Toggle(isOn: appLockBinding) {
                Label("App Lock", systemImage: method.systemImage)
                    .labelStyle(.quietIcon)
            }
            .disabled(isConfirmingChange || (!method.isAvailable && !isAppLockEnabled))
        } footer: {
            Text(method.isAvailable
                 ? "Asks for \(method.name) when you open CreatorOS."
                 : "Set a passcode in the Settings app to use App Lock.")
        }
    }

    private var labsSection: some View {
        Section {
            Toggle(isOn: $asksAboutThis) {
                Label("Ask About This", systemImage: "questionmark.bubble")
                    .labelStyle(.quietIcon)
            }
            // The build switch needs the paid developer program and the
            // Private Cloud Compute entitlement; see FeatureFlags.
            if FeatureFlags.privateCloudComputeBuildEnabled {
                Toggle(isOn: $usesPrivateCloud) {
                    Label("Longer drafts with Private Cloud Compute", systemImage: "cloud")
                        .labelStyle(.quietIcon)
                }
            }
        } header: {
            SectionHeader("Labs").textCase(nil)
        } footer: {
            Text(FeatureFlags.privateCloudComputeBuildEnabled
                 ? "Experimental, and off until you turn them on. Ask About This answers questions on a video or your channel from YouTube's counts. Longer drafts fall back to this iPhone when unavailable."
                 : "Experimental, and off until you turn it on. Ask About This answers questions on a video or your channel from YouTube's counts, on this iPhone.")
        }
    }

    /// Turning the lock on or off asks for Face ID or the passcode first, so
    /// someone holding an unlocked phone can't quietly switch it off, and
    /// so the user knows it works before relying on it. It also asks again
    /// after a minute or more in the background; the passcode is a backup.
    private var appLockBinding: Binding<Bool> {
        Binding(
            get: { isAppLockEnabled },
            set: { newValue in
                isConfirmingChange = true
                Task {
                    let reason = newValue ? "Turn on App Lock" : "Turn off App Lock"
                    let result = await AppLock.authenticate(reason: reason)
                    // Turning it off is allowed without a check if the device
                    // has no passcode any more: there's nothing to check.
                    if result == .success || (!newValue && result == .unavailable) {
                        isAppLockEnabled = newValue
                    }
                    method = AppLock.currentMethod()
                    isConfirmingChange = false
                }
            }
        )
    }
}

/// Where a Settings row leads.
enum SettingsRoute: Hashable {
    case account
    case profileOnWeb
    case channelMemory
    case notifications
    case takeABreak
    case about
    case diagnostics
}

#Preview("Signed out") {
    SettingsView()
        .preferredColorScheme(.dark)
}
