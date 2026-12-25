//
//  FirstRun.swift
//  CreatorOS
//
//  The first minute's rules. It shows the product instead of describing
//  it: page one asks what the next video is about and saves the answer as
//  a real idea; page two is an account or not; page three, only once
//  signed in, is YouTube. Skip is on every page, so skipping everything
//  takes two taps (the idea, then the account). It asks for no
//  permissions: camera, microphone and notifications are asked for only
//  when a feature first needs them.
//
//  The idea typed on page one becomes Home's hero (`hero(in:pin:now:)`),
//  and survives signing in: the account page says that signing in takes
//  it along, and AuthSession uploads it without asking again.
//

import Foundation

nonisolated enum FirstRun {

    /// Set once the flow is finished or skipped. Kept on this iPhone.
    static let completedKey = "firstRunCompleted"
    /// Set once the Channel Memory interview has been offered and declined
    /// (Home's row), or offered by an earlier version, so it isn't offered
    /// again. The interview is always in Settings › Channel Memory.
    static let interviewOfferedKey = "memoryInterviewOffered"

    enum Step: Int, CaseIterable, Identifiable, Hashable, Sendable {
        case idea, account, channel

        var id: Self { self }

        /// YouTube needs an account, so its page is only there signed in.
        static func steps(isSignedIn: Bool) -> [Step] {
            isSignedIn ? [.idea, .account, .channel] : [.idea, .account]
        }

        func next(isSignedIn: Bool) -> Step? {
            let steps = Self.steps(isSignedIn: isSignedIn)
            guard let index = steps.firstIndex(of: self), index + 1 < steps.count else { return nil }
            return steps[index + 1]
        }

        var previous: Step? { Step(rawValue: rawValue - 1) }

        /// "Step 2 of 3", for VoiceOver.
        func position(isSignedIn: Bool) -> String {
            let steps = Self.steps(isSignedIn: isSignedIn)
            let index = (steps.firstIndex(of: self) ?? 0) + 1
            return "Step \(index) of \(steps.count)"
        }
    }

    /// Where Skip goes: past the idea to the account choice; from the
    /// account or YouTube, out of the flow (nil) and onto Home. So skipping
    /// everything is two taps.
    static func afterSkipping(_ step: Step) -> Step? {
        step == .idea ? .account : nil
    }

    /// Shown once, to people who haven't finished or skipped it. Someone
    /// already signed in when this version arrives has been using the app,
    /// so they aren't walked through it.
    static func shouldShow(hasCompleted: Bool, isSignedIn: Bool) -> Bool {
        !hasCompleted && !isSignedIn
    }

    // MARK: The first idea as Home's hero

    /// The idea typed on page one, and when.
    struct HeroPin: Codable, Hashable, Sendable {
        var ideaID: Idea.ID
        var pinnedAt: Date
    }

    /// The pin leads Home for its first week; after that Home picks as
    /// usual (soonest due, else most recently changed).
    static let pinDuration: TimeInterval = 7 * 24 * 60 * 60

    /// Home's hero: the first-run idea while it's pinned, still in progress
    /// and nothing else is overdue; otherwise NextStep's usual pick. An
    /// overdue video always wins, because that's what needs doing next.
    static func hero(in videos: [NextStep.Video], pin: HeroPin?, now: Date = .now) -> NextStep.Video? {
        let usual = NextStep.pick(videos)
        guard let pin, now < pin.pinnedAt.addingTimeInterval(pinDuration) else { return usual }
        guard let pinned = videos.first(where: { $0.stage != .published && $0.ideaID == pin.ideaID }) else {
            return usual
        }
        let isOtherOverdue = videos.contains { video in
            video.id != pinned.id && video.stage != .published
                && video.dueDate.map { DueDate.isOverdue($0, now: now) } == true
        }
        return isOtherOverdue ? usual : pinned
    }

    /// Where the pin is kept. Tests pass their own defaults.
    struct PinStore {
        static let key = "firstRunHeroPin"
        let defaults: UserDefaults

        init(defaults: UserDefaults = .standard) {
            self.defaults = defaults
        }

        var pin: HeroPin? {
            get {
                defaults.data(forKey: Self.key).flatMap { try? JSONDecoder().decode(HeroPin.self, from: $0) }
            }
            nonmutating set {
                if let newValue, let data = try? JSONEncoder().encode(newValue) {
                    defaults.set(data, forKey: Self.key)
                } else {
                    defaults.removeObject(forKey: Self.key)
                }
            }
        }
    }
}

extension NextStep.Video {
    /// The idea this video came from, however far it has got.
    nonisolated var ideaID: Idea.ID? {
        idea?.id ?? room?.ideaID ?? item?.ideaId
    }
}
