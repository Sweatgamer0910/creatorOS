//
//  HomeGreetingTests.swift
//  CreatorOSTests
//
//  Home's greeting: the time of day, the first name only, nothing without
//  a name, and the name cached with the account's store so signing out
//  (a wipe) forgets it.
//

import Foundation
import Testing
@testable import CreatorOS

@MainActor
@Suite("Home greeting")
struct HomeGreetingTests {

    private func at(hour: Int) -> Date {
        var components = DateComponents(year: 2026, month: 12, day: 22, hour: hour)
        components.calendar = .current
        return components.date!
    }

    @Test func theTimeOfDayPicksTheWords() {
        #expect(HomeGreeting.salutation(at: at(hour: 8)) == "Good morning")
        #expect(HomeGreeting.salutation(at: at(hour: 12)) == "Good afternoon")
        #expect(HomeGreeting.salutation(at: at(hour: 19)) == "Good evening")
        #expect(HomeGreeting.salutation(at: at(hour: 2)) == "Good evening")
    }

    @Test func onlyTheFirstNameIsUsed() {
        #expect(HomeGreeting.line(name: "Sam Rivera", at: at(hour: 19)) == "Good evening, Sam")
        #expect(HomeGreeting.line(name: "  Sam  ", at: at(hour: 8)) == "Good morning, Sam")
    }

    @Test func noNameNoGreeting() {
        #expect(HomeGreeting.line(name: nil, at: at(hour: 8)) == nil)
        #expect(HomeGreeting.line(name: "   ", at: at(hour: 8)) == nil)
    }

    @Test func theTitleIsTheDateInWords() {
        let title = HomeGreeting.title(for: at(hour: 9))
        #expect(title.rangeOfCharacter(from: .decimalDigits) != nil)
        #expect(title.count > HomeGreeting.shortTitle(for: at(hour: 9)).count)
    }

    @Test func theNameIsKeptWithTheStoreAndWipedWithIt() {
        let store = LocalStore(owner: .account, location: .inMemory)
        store.setDisplayName(" Sam Rivera ")
        #expect(store.displayName == "Sam Rivera")

        store.setDisplayName("")
        #expect(store.displayName == nil)

        store.setDisplayName("Sam")
        store.wipe()
        #expect(store.displayName == nil)
    }
}
