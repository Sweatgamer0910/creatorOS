//
//  UITestSupport.swift
//  CreatorOSUITests
//
//  Launching CreatorOS for a UI test, and the few steps several flows share.
//  The app reads the launch arguments in UITestMode (debug builds only): a
//  clean slate on sample data, the sample teammates, and no network.
//
//  Elements are found by their accessibility labels, the same words
//  VoiceOver reads, so a test that can't find a control usually means
//  VoiceOver can't either.
//

import Foundation
import Testing
import XCUIAutomation

/// How each test starts.
enum LaunchState {
    /// A fresh install: the first run shows.
    case firstLaunch
    /// The first run is done, signed out, sample videos on this iPhone.
    case signedOut
    /// Signed in to a pretend account answered on the device.
    case signedIn

    var arguments: [String] {
        switch self {
        case .firstLaunch: ["-uiTesting"]
        case .signedOut: ["-uiTesting", "-uiTestSkipFirstRun"]
        case .signedIn: ["-uiTesting", "-uiTestSkipFirstRun", "-uiTestSignedIn"]
        }
    }
}

/// How long to wait for a screen to appear. Generous, because the
/// Simulator can be slow on a busy Mac; a passing step doesn't wait.
let screenTimeout: TimeInterval = 15

@MainActor
extension XCUIApplication {

    /// Launches the app, runs the test's steps, and always closes the app
    /// afterwards, so the next test's launch doesn't have to.
    static func run(_ state: LaunchState, _ steps: (XCUIApplication) throws -> Void) rethrows {
        let app = XCUIApplication()
        app.launchArguments = state.arguments
        app.launch()
        defer { app.terminate() }
        try steps(app)
    }

    /// The first button whose label starts with this text: rows read their
    /// title first, then their stage.
    func button(startingWith text: String) -> XCUIElement {
        buttons.matching(NSPredicate(format: "label BEGINSWITH %@", text)).firstMatch
    }

    /// Anything on screen whose label contains this text.
    func anything(containing text: String) -> XCUIElement {
        descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    func openTab(_ title: String) throws {
        let tab = tabBars.buttons[title]
        try requireToAppear(tab, "the \(title) tab")
        tab.tap()
    }

    /// Saves an idea from the capture bar in Ideas.
    func addIdea(_ title: String) throws {
        try openTab("Ideas")
        let field = textFields["New idea"]
        try requireToAppear(field, "the capture bar")
        field.tap()
        field.typeText(title)
        buttons["Save idea"].tap()
        try requireToAppear(button(startingWith: title), "the new idea's row")
    }

    /// From Ideas, opens the idea's Video Room.
    func openRoom(_ title: String) throws {
        try tapAndWait(button(startingWith: title), until: navigationBars["Video Room"], "the Video Room")
    }

    /// Scrolls the screen up until the element can be tapped.
    func scrollToReveal(_ element: XCUIElement, attempts: Int = 6) {
        for _ in 0..<attempts where !(element.exists && element.isHittable) {
            swipeUp()
        }
    }
}

/// Taps, then waits for what the tap should show. A tap that lands while a
/// screen is still settling (a zoom, a row opening) can be dropped, so it
/// taps again, up to three times, before failing.
@MainActor
func tapAndWait(
    _ element: XCUIElement, until result: XCUIElement, _ what: String,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    try requireToAppear(element, "the control that shows \(what)", sourceLocation: sourceLocation)
    for _ in 0..<2 {
        if element.isHittable { element.tap() }
        if result.waitForExistence(timeout: 5) { return }
    }
    if element.exists, element.isHittable { element.tap() }
    try requireToAppear(result, what, sourceLocation: sourceLocation)
}

/// Stops the test, saying what didn't appear, if it doesn't in time. The
/// screen's accessibility tree is attached to the result, to see what was
/// there instead.
@MainActor
func requireToAppear(
    _ element: XCUIElement, _ what: String, timeout: TimeInterval = screenTimeout,
    sourceLocation: SourceLocation = #_sourceLocation
) throws {
    guard element.waitForExistence(timeout: timeout) else {
        let app = XCUIApplication()
        let screen = app.debugDescription
        Attachment.record(screen, named: "Screen without \(what).txt", sourceLocation: sourceLocation)
        try #require(Bool(false), "Expected \(what) to appear (app state \(app.state.rawValue))", sourceLocation: sourceLocation)
        return
    }
}
