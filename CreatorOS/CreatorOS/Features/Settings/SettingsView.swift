//
//  SettingsView.swift
//  CreatorOS
//
//  Native settings, opened from the profile button on every tab. App Lock
//  lives here; profile, YouTube connection, sign-out and account deletion
//  are still the website's /settings page, one tap in.
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppLock.enabledKey) private var isAppLockEnabled = false
    @State private var method = AppLock.currentMethod()
    @State private var isConfirmingChange = false
    @Environment(\.dismiss) private var dismiss

    private enum Route: Hashable {
        case account
    }

    var body: some View {
        NavigationStack {
            List {
                securitySection
                accountSection
            }
            .scrollContentBackground(.hidden)
            .background(Theme.Palette.background)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(for: Route.self) { _ in
                OwnedWebPageView(url: AppConfig.settingsURL)
                    .navigationTitle("Account")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: isAppLockEnabled)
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

    private var accountSection: some View {
        Section {
            NavigationLink(value: Route.account) {
                Label("Profile and account", systemImage: "person.crop.circle")
            }
        } header: {
            Text("Account")
        } footer: {
            Text("Your profile, YouTube connection, sign-out and account deletion.")
        }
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
