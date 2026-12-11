//
//  TabChrome.swift
//  CreatorOS
//
//  The native chrome around each tab's page: a navigation bar with the tab
//  title and the profile button, plus the settings sheet it opens.
//

import SwiftUI

/// Wraps a tab's page in a navigation stack with the shared top bar.
struct TabScreen<Page: View>: View {
    let tab: AppTab
    let onShowProfile: () -> Void
    @ViewBuilder let page: Page

    var body: some View {
        NavigationStack {
            page
                .navigationTitle(tab.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        ProfileButton(action: onShowProfile)
                    }
                }
        }
    }
}

/// Top-bar button that opens account and settings.
struct ProfileButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Account and settings")
    }
}

/// The site's /settings page in a sheet, so it's reachable from every tab
/// (including account deletion, which Apple requires in-app).
struct SettingsSheet: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            OwnedWebPageView(url: AppConfig.settingsURL)
                .navigationTitle("Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }
                    }
                }
        }
    }
}

#Preview("Tab screen") {
    TabScreen(tab: .ideas, onShowProfile: {}) {
        EmptyStateView(
            systemImage: "lightbulb",
            title: "Ideas",
            message: "Each tab wraps its page in this top bar."
        )
    }
    .preferredColorScheme(.dark)
}

#Preview("Settings sheet") {
    SettingsSheet()
        .preferredColorScheme(.dark)
}
