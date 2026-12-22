//
//  TabRouterTests.swift
//  CreatorOSTests
//
//  Tapping the current tab again: the first tap goes back to the tab's
//  root, the next scrolls it to the top. Each tab keeps its own path, and
//  Growth keeps the raw value `coach` so saved links still open it.
//

import SwiftUI
import Testing
@testable import CreatorOS

@MainActor
@Suite("Tab router: tapping the current tab again")
struct TabRouterTests {

    @Test func aTapOnADeepTabPopsToRootWithoutScrolling() {
        let router = TabRouter()
        router.paths[.scripts] = NavigationPath(["a script"])

        router.reselect(.scripts)

        #expect(router.paths[.scripts]?.isEmpty == true)
        #expect(router.popRequest(for: .scripts) == 1)
        #expect(router.scrollRequest(for: .scripts) == 0)
    }

    @Test func aTapOnTheRootScrollsToTheTop() {
        let router = TabRouter()

        router.reselect(.home)
        router.reselect(.home)

        #expect(router.scrollRequest(for: .home) == 2)
        #expect(router.popRequest(for: .home) == 0)
    }

    @Test func anItemPushCountsAsDeepUntilItCloses() {
        let router = TabRouter()
        router.itemPush(in: .ideas, isShowing: true)

        router.reselect(.ideas)
        #expect(router.popRequest(for: .ideas) == 1)

        // The pushed screen closing after the pop doesn't leave the count
        // negative, so the next tap scrolls.
        router.itemPush(in: .ideas, isShowing: false)
        router.reselect(.ideas)
        #expect(router.scrollRequest(for: .ideas) == 1)
    }

    @Test func otherTabsKeepTheirPaths() {
        let router = TabRouter()
        router.paths[.pipeline] = NavigationPath(["a card"])
        router.paths[.scripts] = NavigationPath(["a script"])

        router.reselect(.scripts)

        #expect(router.paths[.pipeline]?.count == 1)
        #expect(router.popRequest(for: .pipeline) == 0)
    }

    @Test func growthKeepsTheCoachRawValue() {
        #expect(AppTab(rawValue: "coach") == .coach)
        #expect(AppTab.coach.title == "Growth")
        #expect(AppTab.coach.systemImage == "chart.line.uptrend.xyaxis")
    }
}
