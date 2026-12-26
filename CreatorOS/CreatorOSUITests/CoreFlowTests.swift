//
//  CoreFlowTests.swift
//  CreatorOSUITests
//
//  The core flows end to end, on sample data (prompt 41): first run, adding
//  an idea, its room, writing a script section, accepting a Writer draft,
//  moving the video through the stages, opening filming and deleting the
//  account. Each test launches a clean app (see UITestSupport).
//
//  What these can't check, a person checks on a real iPhone before each
//  TestFlight build: docs/QA_CHECKLIST.md.
//
//  Known flake (December 2026, Xcode 27.3 Simulators): now and then the
//  test runner loses the app's accessibility tree right after a tap. Every
//  query then comes back empty at once, the failure says "app state 4"
//  (still running), and terminating fails with pid 0. There's no crash
//  report. A rerun passes. If one test fails that way, rerun it before
//  looking for a bug.
//

import Foundation
import Testing
import XCUIAutomation

@MainActor
@Suite("Core flows", .serialized)
struct CoreFlowTests {

    @Test("First run: the first idea is saved and waits on Home")
    func firstRun() throws {
        try XCUIApplication.run(.firstLaunch) { app in
            let title = "My first video in one take"

            try requireToAppear(app.staticTexts["What's your next video about?"], "the first page")
            var field = app.textFields["Your next video"]
            if !field.exists { field = app.textViews["Your next video"] }
            field.tap()
            field.typeText(title)
            app.buttons["Continue"].tap()

            // Saved, then on to the account page without another tap.
            let withoutAccount = app.buttons["Continue Without an Account"]
            try requireToAppear(withoutAccount, "the account page")
            withoutAccount.tap()

            try requireToAppear(app.tabBars.buttons["Home"], "the tab bar")
            try requireToAppear(app.anything(containing: title), "the idea as Home's next video")
            try app.openTab("Ideas")
            try requireToAppear(app.button(startingWith: title), "the idea in Idea Lab")
        }
    }

    @Test("Adding an idea puts it in Idea Lab at the Idea stage")
    func addIdea() throws {
        try XCUIApplication.run(.signedOut) { app in
            let title = "Editing a whole video on a phone"

            try app.addIdea(title)
            let row = app.button(startingWith: title)
            #expect(row.label.contains("Stage: Idea, 1 of 5"))
        }
    }

    @Test("An idea opens its Video Room")
    func openRoom() throws {
        try XCUIApplication.run(.signedOut) { app in
            let title = "Thirty days of shorts"

            try app.addIdea(title)
            try app.openRoom(title)
            try requireToAppear(app.buttons[title], "the room's title")
            #expect(app.anything(containing: "Stage: Idea, 1 of 5").exists)
            #expect(app.button(startingWith: "Script, Not started").exists)
        }
    }

    @Test("Writing a script section, then accepting the Writer's draft")
    func writeAndAcceptDraft() throws {
        try XCUIApplication.run(.signedOut) { app in
            let title = "Filming in one take"
            let opening = "I filmed a whole video in one take."

            try app.addIdea(title)
            try app.openRoom(title)
            // The script page opens on the hook, ready to type.
            let hook = app.textViews["Hook text"]
            try tapAndWait(app.buttons["Start Script"].firstMatch, until: hook, "the script's hook")
            hook.typeText(opening)
            #expect(hook.value as? String == opening)

            // The Writer steps back while typing; it's back once the keyboard is.
            app.buttons["Done"].firstMatch.tap()
            try requireToAppear(app.anything(containing: "8 words"), "the hook's word count")
            // The draft is labeled, and the hook is untouched until accepted.
            let accept = app.buttons["Accept"]
            try tapAndWait(app.buttons["Draft the next beat of the hook"], until: accept, "the Writer's draft")
            #expect(app.anything(containing: "Draft by the Writer").exists)
            #expect(app.anything(containing: "Sample answer").exists)
            #expect(app.anything(containing: "confidence").exists)
            #expect(hook.value as? String == opening)

            accept.tap()
            let accepted = try #require(hook.value as? String)
            #expect(accepted.hasPrefix(opening))
            #expect(accepted.count > opening.count)
            #expect(!app.buttons["Accept"].waitForExistence(timeout: 2))
        }
    }

    @Test("Moving a video through every stage")
    func moveThroughStages() throws {
        try XCUIApplication.run(.signedOut) { app in
            let title = "A studio for fifty dollars"

            try app.addIdea(title)
            try app.openRoom(title)
            let stages = ["Scripted", "Filming", "Editing", "Published"]
            for (index, stage) in stages.enumerated() {
                try tapAndWait(
                    app.buttons[stage].firstMatch,
                    until: app.anything(containing: "Stage: \(stage), \(index + 2) of 5"),
                    "the room at \(stage)"
                )
            }

            // Idea Lab shows where it ended up.
            app.navigationBars["Video Room"].buttons["Ideas"].tap()
            try requireToAppear(app.button(startingWith: title), "the idea's row")
            #expect(app.button(startingWith: title).label.contains("Stage: Published, 5 of 5"))
        }
    }

    @Test("Filming opens from the room (the Simulator has no camera)")
    func startFilming() throws {
        try XCUIApplication.run(.signedOut) { app in
            let title = "Talking to camera for the first time"

            try app.addIdea(title)
            try app.openRoom(title)
            let takes = app.button(startingWith: "Takes")
            app.scrollToReveal(takes)
            // The row opens to its takes, then Film a Take is below them.
            let film = app.buttons["Film a Take"]
            try tapAndWait(takes, until: film, "Film a Take")
            app.scrollToReveal(film)

            // On the Simulator the screen opens and says the camera isn't there.
            let close = app.buttons["Close Filming"]
            try tapAndWait(film, until: close, "the filming screen")
            #expect(app.staticTexts["The camera isn't available"].exists)
            close.tap()
            // Back in the room (its bar shows the video's title once scrolled).
            try requireToAppear(film, "the room again")
            #expect(!close.exists)
        }
    }

    @Test("Deleting the account signs out")
    func deleteAccount() throws {
        try XCUIApplication.run(.signedIn) { app in

            let settings = app.buttons["Account and settings"].firstMatch
            try requireToAppear(settings, "the settings button")
            settings.tap()
            let account = app.button(startingWith: "Test Creator")
            try requireToAppear(account, "the account row")
            account.tap()

            let delete = app.buttons["Delete Account"]
            try requireToAppear(delete, "Delete Account")
            delete.tap()
            try requireToAppear(app.staticTexts["Delete your CreatorOS account?"], "the confirmation")
            // The dialog's button is the last one with that label.
            let confirm = app.buttons.matching(identifier: "Delete Account").allElementsBoundByIndex.last
            try #require(confirm).tap()

            // Signed out: Settings offers Sign In, and nothing of the account is left.
            try requireToAppear(app.anything(containing: "Sync your work with creatoros.onl"), "Sign In in Settings")
            #expect(!app.anything(containing: "Test Creator").exists)
        }
    }
}
