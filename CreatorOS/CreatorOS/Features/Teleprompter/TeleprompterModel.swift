//
//  TeleprompterModel.swift
//  CreatorOS
//
//  Where the script is scrolled to. Rather than nudging an offset every
//  frame, it stores where scrolling started and when, and works out the
//  position for any moment: smooth at any frame rate, and speed changes,
//  pauses and drags never make the text jump.
//

import Foundation

@Observable
@MainActor
final class TeleprompterModel {

    private(set) var isPlaying = false
    /// Offset in points when playback last (re)started or paused.
    private var baseOffset: Double = 0
    private var startedAt: Date?

    /// Scroll position at `date`, given the speed in points per second.
    func offset(at date: Date, speed: Double) -> Double {
        guard let startedAt else { return baseOffset }
        return baseOffset + date.timeIntervalSince(startedAt) * speed
    }

    func play(at date: Date = .now) {
        guard !isPlaying else { return }
        startedAt = date
        isPlaying = true
    }

    /// Stops scrolling. `limit` is the end of the script.
    func pause(at date: Date = .now, speed: Double, limit: Double) {
        baseOffset = min(offset(at: date, speed: speed), limit)
        startedAt = nil
        isPlaying = false
    }

    /// Call before the speed changes, with the old speed, so the position
    /// carries on from where it is instead of jumping.
    func rebase(at date: Date = .now, speed: Double) {
        baseOffset = offset(at: date, speed: speed)
        if isPlaying { startedAt = date }
    }

    /// Moves by a drag. Positive goes further into the script.
    func scrub(by delta: Double, at date: Date = .now, speed: Double, limit: Double) {
        baseOffset = min(max(offset(at: date, speed: speed) + delta, 0), limit)
        if isPlaying { startedAt = date }
    }

    func restart(at date: Date = .now) {
        baseOffset = 0
        if isPlaying { startedAt = date }
    }
}
