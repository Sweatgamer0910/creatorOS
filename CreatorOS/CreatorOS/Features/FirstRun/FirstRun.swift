//
//  FirstRun.swift
//  CreatorOS
//
//  The first-run flow's steps and when it shows. Four short screens, every
//  one skippable: what CreatorOS does, an account (or not), YouTube
//  (optional), and the Channel Memory interview offer. It asks for no
//  permissions: camera, microphone and notifications are asked for only
//  when a feature first needs them.
//

import Foundation

nonisolated enum FirstRun {

    /// Set once the flow is finished or skipped. Kept on this iPhone.
    static let completedKey = "firstRunCompleted"
    /// The same flag the sign-in sheet checks before offering the interview,
    /// so the offer is made once, here or there.
    static let interviewOfferedKey = "memoryInterviewOffered"

    enum Step: Int, CaseIterable, Identifiable, Hashable, Sendable {
        case welcome, account, channel, memory

        var id: Self { self }

        var next: Step? { Step(rawValue: rawValue + 1) }
        var previous: Step? { Step(rawValue: rawValue - 1) }
        var isLast: Bool { next == nil }

        /// "Step 2 of 4", for VoiceOver.
        var position: String { "Step \(rawValue + 1) of \(Step.allCases.count)" }
    }

    /// Shown once, to people who haven't finished or skipped it. Someone
    /// already signed in when this version arrives has been using the app,
    /// so they aren't walked through it.
    static func shouldShow(hasCompleted: Bool, isSignedIn: Bool) -> Bool {
        !hasCompleted && !isSignedIn
    }
}
