//
//  TabChrome.swift
//  CreatorOS
//
//  The native chrome around each tab's page: a navigation bar with the tab
//  title and the profile button that opens Settings.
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
        Button {
            action()
        } label: {
            Image(systemName: "person.crop.circle")
        }
        .accessibilityLabel("Account and settings")
    }
}

#Preview("Tab screen") {
    TabScreen(tab: .ideas, onShowProfile: {}) {
        EmptyStateView(
            systemImage: "lightbulb",
            title: "Ideas",
            message: "Each tab wraps its page in this top bar."
        )
        .frame(maxHeight: .infinity)
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}
