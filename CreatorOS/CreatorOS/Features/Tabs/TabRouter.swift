//
//  TabRouter.swift
//  CreatorOS
//
//  Each tab's navigation, kept while switching tabs, and what tapping the
//  current tab again does: the first tap goes back to the tab's root, the
//  next one scrolls the root to the top (the iOS convention).
//
//  Pushes by value live in the tab's NavigationPath. Screens that push
//  with `navigationDestination(item:)` use `tabDestination(item:)`
//  instead, which counts the push and clears it when the tab pops to root.
//

import SwiftUI

@Observable
@MainActor
final class TabRouter {
    /// Each tab's pushed values. Kept while another tab is showing.
    var paths: [AppTab: NavigationPath] = [:]
    /// Bumped when a tab pops to its root; item-based pushes clear on it.
    private(set) var popRequests: [AppTab: Int] = [:]
    /// Bumped when a tab's root should scroll to the top.
    private(set) var scrollRequests: [AppTab: Int] = [:]
    /// Item-based pushes showing in each tab (not in the path).
    private var itemPushes: [AppTab: Int] = [:]
    /// A screen asked to switch tabs (Home's channel row opens Growth).
    /// The tab bar switches and clears it.
    var requestedTab: AppTab?

    func path(for tab: AppTab) -> Binding<NavigationPath> {
        Binding(
            get: { self.paths[tab] ?? NavigationPath() },
            set: { self.paths[tab] = $0 }
        )
    }

    /// The tab that's already showing was tapped again.
    func reselect(_ tab: AppTab) {
        let isDeep = !(paths[tab]?.isEmpty ?? true) || (itemPushes[tab] ?? 0) > 0
        if isDeep {
            paths[tab] = NavigationPath()
            itemPushes[tab] = 0
            popRequests[tab, default: 0] += 1
        } else {
            scrollRequests[tab, default: 0] += 1
        }
    }

    func popRequest(for tab: AppTab) -> Int { popRequests[tab] ?? 0 }
    func scrollRequest(for tab: AppTab) -> Int { scrollRequests[tab] ?? 0 }

    func itemPush(in tab: AppTab, isShowing: Bool) {
        itemPushes[tab] = max(0, (itemPushes[tab] ?? 0) + (isShowing ? 1 : -1))
    }
}

// MARK: - Environment

/// The tab a view is in, and its router. Nil outside the tab bar (sheets,
/// previews), where the helpers below do nothing extra.
struct TabContext {
    let tab: AppTab
    let router: TabRouter
}

extension EnvironmentValues {
    @Entry var tabContext: TabContext?
}

/// The id a tab root's first content carries, so a second tap on its tab
/// can scroll back to it.
enum TabScrollTop {
    static let id = "tab-scroll-top"
}

extension View {
    /// Marks the top of a tab root's scrolling content.
    func tabScrollTop() -> some View {
        id(TabScrollTop.id)
    }

    /// `navigationDestination(item:)` that also pops when the tab is
    /// tapped again (see TabRouter).
    func tabDestination<Item: Hashable, Destination: View>(
        item: Binding<Item?>,
        @ViewBuilder destination: @escaping (Item) -> Destination
    ) -> some View {
        modifier(TabItemDestination(item: item, destination: destination))
    }
}

private struct TabItemDestination<Item: Hashable, Destination: View>: ViewModifier {
    @Binding var item: Item?
    let destination: (Item) -> Destination
    @Environment(\.tabContext) private var context

    func body(content: Content) -> some View {
        content
            .navigationDestination(item: $item, destination: destination)
            .onChange(of: item != nil) { _, isShowing in
                guard let context else { return }
                context.router.itemPush(in: context.tab, isShowing: isShowing)
            }
            .onChange(of: context.map { $0.router.popRequest(for: $0.tab) } ?? 0) {
                item = nil
            }
    }
}
