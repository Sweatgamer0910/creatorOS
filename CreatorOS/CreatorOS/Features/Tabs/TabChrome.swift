//
//  TabChrome.swift
//  CreatorOS
//
//  The native chrome around each tab's page: a navigation stack bound to
//  the tab's path (TabRouter), a large title on the root, and the profile
//  button that opens Settings. The bars are the system's own (Liquid
//  Glass on iOS 26 and later): no custom backgrounds, and content scrolls
//  under them.
//

import SwiftUI

/// Wraps a tab's page in a navigation stack with the shared top bar.
struct TabScreen<Page: View>: View {
    let tab: AppTab
    let router: TabRouter
    let onShowProfile: () -> Void
    @ViewBuilder let page: Page

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack(path: router.path(for: tab)) {
            ScrollViewReader { proxy in
                page
                    .onChange(of: router.scrollRequest(for: tab)) {
                        withAnimation(reduceMotion ? nil : Theme.Motion.premiumOut) {
                            proxy.scrollTo(TabScrollTop.id, anchor: .topLeading)
                        }
                    }
            }
            .navigationTitle(tab.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                // The profile button is its own group: a screen's own
                // actions (New Script, Add) do a different job.
                if #available(iOS 26, *) {
                    ToolbarSpacer(.fixed, placement: .topBarTrailing)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ProfileButton(action: onShowProfile)
                }
            }
        }
        .environment(\.tabContext, TabContext(tab: tab, router: router))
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
    TabScreen(tab: .ideas, router: TabRouter(), onShowProfile: {}) {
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
