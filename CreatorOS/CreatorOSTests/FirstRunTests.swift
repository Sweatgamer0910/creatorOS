//
//  FirstRunTests.swift
//  CreatorOSTests
//
//  The first-run flow: its order, when it shows, and that it shares the
//  interview offer with the sign-in sheet so the offer is made once.
//

import Testing
@testable import CreatorOS

@Suite("First run")
struct FirstRunTests {

    @Test func fourStepsInOrder() {
        #expect(FirstRun.Step.allCases == [.welcome, .account, .channel, .memory])
        #expect(FirstRun.Step.welcome.previous == nil)
        #expect(FirstRun.Step.welcome.next == .account)
        #expect(FirstRun.Step.memory.next == nil)
        #expect(FirstRun.Step.memory.isLast)
        #expect(FirstRun.Step.channel.position == "Step 3 of 4")
    }

    @Test func showsOnceAndNotToPeopleAlreadySignedIn() {
        #expect(FirstRun.shouldShow(hasCompleted: false, isSignedIn: false))
        #expect(!FirstRun.shouldShow(hasCompleted: true, isSignedIn: false))
        #expect(!FirstRun.shouldShow(hasCompleted: false, isSignedIn: true))
    }

    @Test func theInterviewOfferIsSharedWithSignIn() {
        #expect(FirstRun.interviewOfferedKey == "memoryInterviewOffered")
    }
}
