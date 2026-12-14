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
    @AppStorage(FeatureFlags.privateCloudComputeKey) private var usesPrivateCloud = false
    @AppStorage(Reminders.enabledKey) private var usesReminders = false
    @State private var breakDays = BreakMode.defaultDays
    @State private var method = AppLock.currentMethod()
    @State private var isConfirmingChange = false
    @State private var isChangingReminders = false
    @State private var isShowingRemindersDenied = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.creatorAPI) private var api
    private let reminders = Reminders.shared
    private let session = AuthSession.shared
    private let breakMode = BreakMode.shared

    @State private var path: [Route] = []

    private enum Route: Hashable {
        case account
        case channelMemory
        case diagnostics
    }

    var body: some View {
        NavigationStack(path: $path) {
            List {
                securitySection
                notificationsSection
                breakSection
                teamSection
                // Only experimental features live in Labs; hidden when
                // there are none in this build.
                if FeatureFlags.privateCloudComputeBuildEnabled {
                    labsSection
                }
                AccountSection(showWebAccount: { path.append(Route.account) })
                diagnosticsSection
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
                case .diagnostics:
                    DiagnosticsView()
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
        .sensoryFeedback(.selection, trigger: usesPrivateCloud)
        .sensoryFeedback(.selection, trigger: breakMode.until)
    }

    /// Break mode: pause reminders and the Producer's nudges for a while.
    private var breakSection: some View {
        Section {
            if let returnDay = breakMode.until {
                LabeledContent {
                    Text(BreakMode.label(for: BreakMode.lastDay(before: returnDay)))
                } label: {
                    Label("On a break until", systemImage: "moon.zzz")
                }
                Button("End Break") {
                    breakMode.end()
                    Task { await reminders.reschedule(using: api) }
                }
            } else {
                Picker(selection: $breakDays) {
                    ForEach(BreakMode.dayOptions, id: \.self) { days in
                        Text(days == 1 ? "Today only" : "\(days) days").tag(days)
                    }
                } label: {
                    Label("Length", systemImage: "moon.zzz")
                }
                Button("Start Break") {
                    breakMode.start(days: breakDays)
                    Task { await reminders.reschedule(using: api) }
                }
            }
        } header: {
            Text("Break")
        } footer: {
            Text(breakFooter)
        }
    }

    private var breakFooter: String {
        if let returnDay = breakMode.until {
            return "Due-date reminders and the Producer's nudges are paused. They pick up on \(BreakMode.label(for: returnDay)). Your work is all still here."
        }
        let returnDay = BreakMode.returnDay(afterDays: breakDays, from: .now)
        return "Pauses due-date reminders and the Producer's nudges on Home until \(BreakMode.label(for: returnDay)). Nothing is deleted or moved."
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

    private var diagnosticsSection: some View {
        Section {
            NavigationLink(value: Route.diagnostics) {
                Label("Diagnostics", systemImage: "stethoscope")
            }
        } footer: {
            Text("Hang and crash reports from iOS, kept on this iPhone. Nothing is sent anywhere unless you share a report.")
        }
    }

    private var labsSection: some View {
        Section {
            // The build switch needs the paid developer program and the
            // Private Cloud Compute entitlement; see FeatureFlags.
            Toggle(isOn: $usesPrivateCloud) {
                Label("Longer drafts with Private Cloud Compute", systemImage: "cloud")
            }
        } header: {
            Text("Labs")
        } footer: {
            Text("Experimental. The Writer and Researcher draft on Apple's Private Cloud Compute for longer drafts, and fall back to this iPhone when it isn't available.")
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
