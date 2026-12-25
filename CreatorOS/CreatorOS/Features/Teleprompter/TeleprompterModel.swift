//
//  TeleprompterModel.swift
//  CreatorOS
//
//  Where the script is scrolled to. Rather than nudging an offset every
//  frame, it stores where scrolling started and when, and works out the
//  position for any moment: smooth at any frame rate, and speed changes,
//  pauses and drags never make the text jump.
//
//  Pause eases the text to a stop instead of halting it mid-word: speed
//  falls linearly from the reading speed to zero over `easeToStop`, so the
//  position is `base + v·(t − t²/2d)` and it comes to rest `v·d/2` further
//  on. With Reduce Motion it stops at once.
//

import Foundation

@Observable
@MainActor
final class TeleprompterModel {

    private(set) var isPlaying = false
    /// Offset in points when playback last (re)started or paused.
    private var baseOffset: Double = 0
    private var startedAt: Date?

    /// A pause still coasting to rest.
    private struct Easing {
        let startedAt: Date
        let duration: Double
        let speed: Double
        let limit: Double
    }
    private var easing: Easing?

    /// True while the text is still moving after Pause.
    var isEasing: Bool { easing != nil }

    /// Scroll position at `date`, given the speed in points per second.
    func offset(at date: Date, speed: Double) -> Double {
        if let easing {
            let d = easing.duration
            let t = min(max(date.timeIntervalSince(easing.startedAt), 0), d)
            let travelled = easing.speed * (t - t * t / (2 * d))
            return min(baseOffset + travelled, easing.limit)
        }
        guard let startedAt else { return baseOffset }
        return baseOffset + date.timeIntervalSince(startedAt) * speed
    }

    func play(at date: Date = .now) {
        guard !isPlaying else { return }
        settle(at: date)
        startedAt = date
        isPlaying = true
    }

    /// Stops scrolling. `limit` is the end of the script. With `easing`
    /// above zero the text coasts to rest over that many seconds; call
    /// `settle()` once it has.
    func pause(at date: Date = .now, speed: Double, limit: Double, easing duration: Double = 0) {
        baseOffset = min(offset(at: date, speed: speed), limit)
        startedAt = nil
        isPlaying = false
        easing = duration > 0 && baseOffset < limit
            ? Easing(startedAt: date, duration: duration, speed: speed, limit: limit)
            : nil
    }

    /// Ends a coast where it has got to. Safe to call at any time.
    func settle(at date: Date = .now) {
        guard easing != nil else { return }
        baseOffset = offset(at: date, speed: 0)
        easing = nil
    }

    /// Call before the speed changes, with the old speed, so the position
    /// carries on from where it is instead of jumping.
    func rebase(at date: Date = .now, speed: Double) {
        settle(at: date)
        baseOffset = offset(at: date, speed: speed)
        if isPlaying { startedAt = date }
    }

    /// Moves by a drag. Positive goes further into the script.
    func scrub(by delta: Double, at date: Date = .now, speed: Double, limit: Double) {
        settle(at: date)
        baseOffset = min(max(offset(at: date, speed: speed) + delta, 0), limit)
        if isPlaying { startedAt = date }
    }

    func restart(at date: Date = .now) {
        easing = nil
        baseOffset = 0
        if isPlaying { startedAt = date }
    }

    // MARK: Time left

    /// Seconds to the end of the script at this speed. An estimate: it
    /// assumes the speed doesn't change and nobody drags.
    nonisolated static func remaining(offset: Double, contentHeight: Double, speed: Double) -> TimeInterval {
        guard speed > 0, contentHeight > 0 else { return 0 }
        return max(contentHeight - offset, 0) / speed
    }

    /// "About 1:20 left at this speed", rounded to 5 seconds so it doesn't
    /// tick like a precise clock.
    nonisolated static func remainingLabel(_ seconds: TimeInterval) -> String {
        guard seconds >= 1 else { return "At the end" }
        let rounded = max(5, (seconds / 5).rounded() * 5)
        return "About \(FilmingModel.formatted(duration: rounded)) left at this speed"
    }
}
