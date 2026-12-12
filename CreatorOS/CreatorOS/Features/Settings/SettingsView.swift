//
//  SettingsView.swift
//  CreatorOS
//
//  Native settings, opened from the profile button on every tab. App Lock
//  and native sign-in, sign-out and account deletion live here (see
//  AccountSection.swift); profile and YouTube connection
//  are still the website's /settings page, one tap in.
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppLock.enabledKey) private var isAppLockEnabled = false
    @AppStorage(FeatureFlags.nativeIdeaLabKey) private var usesNativeIdeaLab = false
    @AppStorage(FeatureFlags.nativeScriptStudioKey) private var usesNativeScriptStudio = false
    @AppStorage(FeatureFlags.nativeHomeKey) private var usesNativeHome = false
    @AppStorage(FeatureFlags.nativeCoachKey) private var usesNativeCoach = false
    @AppStorage(FeatureFlags.nativePipelineKey) private var usesNativePipeline = false
    @AppStorage(FeatureFlags.privateCloudComputeKey) private var usesPrivateCloud = false
    @AppStorage(Reminders.enabledKey) private var usesReminders = false
    @State private var method = AppLock.currentMethod()
    @State private var isConfirmingChange = false
    @State private var isChangingReminders = false
    @State private var isShowingRemindersDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.creatorAPI) private var api
    private let reminders = Reminders.shared
    private let session = AuthSession.shared

    @State private var path: [Route] = []

    private enum Route: Hashable {
        case account
        case channelMemory
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                securitySection
                notificationsSection
                teamSection
                labsSection
                AccountSection(showWebAccount: { path.append(Route.account) })
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .account:
                    OwnedWebPageView(url: AppConfig.settingsURL)
                        .navigationTitle("Account")
                        .navigationBarTitleDisplayMode(.inline)
                case .channelMemory:
                    ChannelMemoryView()
                }
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task { await reminders.refreshAuthorization() }
            .alert("Notifications are off", isPresented: $isShowingRemindersDenied) {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openNotificationSettingsURLString) {
                        openURL(url)
                    }
                }
                Button("Not Now", role: .cancel) {}
            } message: {
                Text("To get due-date reminders, allow notifications for CreatorOS in the iPhone Settings app.")
            }
        }
        .sensoryFeedback(.selection, trigger: isAppLockEnabled)
        .sensoryFeedback(.selection, trigger: usesReminders)
        .sensoryFeedback(.selection, trigger: usesNativeIdeaLab)
        .sensoryFeedback(.selection, trigger: usesNativeScriptStudio)
        .sensoryFeedback(.selection, trigger: usesNativeHome)
        .sensoryFeedback(.selection, trigger: usesNativeCoach)
        .sensoryFeedback(.selection, trigger: usesNativePipeline)
    }

    private var teamSection: some View {
        Section {
            NavigationLink(value: Route.channelMemory) {
                Label("Channel Memory", systemImage: "brain")
            }
        } header: {
            Text("Your team")
        } footer: {
            Text("What every teammate knows about your channel. You can see, change or delete all of it.")
        }
    }

    private var labsSection: some View {
        Section {
            Toggle(isOn: $usesNativeHome) {
                Label("Native Home (beta)", systemImage: AppTab.home.systemImage)
            }
            Toggle(isOn: $usesNativeIdeaLab) {
                Label("Native Idea Lab (beta)", systemImage: AppTab.ideas.systemImage)
            }
            Toggle(isOn: $usesNativeScriptStudio) {
                Label("Native Script Studio (beta)", systemImage: AppTab.scripts.systemImage)
            }
            Toggle(isOn: $usesNativePipeline) {
                Label("Native Pipeline (beta)", systemImage: AppTab.pipeline.systemImage)
            }
            Toggle(isOn: $usesNativeCoach) {
                Label("Native Coach (beta)", systemImage: AppTab.coach.systemImage)
            }
            // Hidden until the build switch is on (it needs the paid
            // developer program and the Private Cloud Compute entitlement).
            if FeatureFlags.privateCloudComputeBuildEnabled {
                Toggle(isOn: $usesPrivateCloud) {
                    Label("Longer drafts with Private Cloud Compute", systemImage: "cloud")
                }
            }
        } header: {
            Text("Labs")
        } footer: {
            Text(
                session.isSignedIn
                    ? "Shows native screens in place of the website, tab by tab, including the native teleprompter. They read and save your CreatorOS account."
                    : "Shows native screens in place of the website, tab by tab, including the native teleprompter. Until you sign in natively they use sample data on this device, so they don't show your real channel, and changes made there don't reach your account."
            )
        }
    }

    private var securitySection: some View {
        Section {
            Toggle(isOn: appLockBinding) {
                Label("App Lock", systemImage: method.systemImage)
            }
            .disabled(isConfirmingChange || (!method.isAvailable && !isAppLockEnabled))
        } header: {
            Text("Security")
        } footer: {
            Text(
                method.isAvailable
                    ? "Require \(method.name) to open CreatorOS, and again after it's been in the background for a minute or more. Your device passcode works as a backup."
                    : "Set a passcode in the iPhone Settings app to use App Lock."
            )
        }
    }

    private var notificationsSection: some View {
        Section {
            Toggle(isOn: remindersBinding) {
                Label("Due-date reminders", systemImage: "bell.badge")
            }
            .disabled(isChangingReminders)
        } header: {
            Text("Notifications")
        } footer: {
            Text(remindersFooter)
        }
    }

    private var remindersFooter: String {
        if usesReminders && reminders.authorization == .denied {
            return "Notifications are turned off for CreatorOS in the iPhone Settings app, so reminders can't appear."
        }
        if session.isSignedIn {
            return "A reminder at 9 AM on the day a Pipeline video is due, sent from this iPhone."
        }
        return "A reminder at 9 AM on the day a Pipeline video is due, sent from this iPhone. Until you sign in natively, reminders come from the sample pipeline, not your account."
    }

    /// Turning reminders on asks for permission the first time only (the
    /// app never asks at launch). If it was refused before, explain where
    /// to change it instead.
    private var remindersBinding: Binding<Bool> {
        Binding(
            get: { usesReminders },
            set: { newValue in
                isChangingReminders = true
                Task {
                    if newValue {
                        switch await reminders.requestPermission() {
                        case .enabled:
                            usesReminders = true
                            await reminders.reschedule(using: api)
                        case .denied:
                            isShowingRemindersDenied = true
                        }
                    } else {
                        usesReminders = false
                        await reminders.removeAll()
                    }
                    isChangingReminders = false
                }
            }
        )
    }


    /// Turning the lock on or off asks for Face ID or the passcode first, so
    /// someone holding an unlocked phone can't quietly switch it off, and
    /// so the user knows it works before relying on it.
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

#Preview {
    SettingsView()
        .preferredColorScheme(.dark)
}
