//
//  FilmingCountdown.swift
//  CreatorOS
//
//  The countdown before a take: off, 3 or 10 seconds, so the creator can
//  press record (or a volume button) and settle into frame. A tick each
//  second you can feel, a firmer one as recording starts. Pressing record
//  again during the countdown cancels it.
//

import Foundation
import UIKit

/// How long to count down before a take. Remembered between sessions.
nonisolated enum CountdownLength: Int, CaseIterable, Identifiable, Sendable {
    case off = 0
    case three = 3
    case ten = 10

    static let storageKey = "filming.countdown"

    var id: Int { rawValue }
    var seconds: Int { rawValue }

    /// The next setting, for one button that cycles: Off → 3 → 10 → Off.
    var next: CountdownLength {
        let all = Self.allCases
        let index = all.firstIndex(of: self) ?? 0
        return all[(index + 1) % all.count]
    }

    /// "Off", "3s", "10s", on the button.
    var shortLabel: String { self == .off ? "Off" : "\(seconds)s" }

    /// "Countdown off", "3-second countdown", for VoiceOver.
    var accessibilityLabel: String { self == .off ? "Countdown off" : "\(seconds)-second countdown" }
}

/// Runs one countdown. `remaining` drives the big number on screen.
@Observable
@MainActor
final class FilmingCountdown {

    /// Seconds left, or nil when not counting.
    private(set) var remaining: Int?

    /// Waits a second; tests pass one that doesn't.
    typealias Sleep = @Sendable (Duration) async throws -> Void

    private let sleep: Sleep
    private let tick: @MainActor (Int) -> Void
    private var task: Task<Bool, Never>?

    init(
        sleep: @escaping Sleep = { try await Task.sleep(for: $0) },
        tick: @escaping @MainActor (Int) -> Void = { _ in Haptics.impact(.medium) }
    ) {
        self.sleep = sleep
        self.tick = tick
    }

    var isCounting: Bool { remaining != nil }

    /// Counts down from `length`. Returns true when it reached zero (start
    /// recording), false when it was cancelled. Off returns true at once.
    func run(_ length: CountdownLength) async -> Bool {
        guard length != .off else { return true }
        cancel()
        let sleep = sleep
        let task = Task { @MainActor [weak self] () -> Bool in
            for second in stride(from: length.seconds, through: 1, by: -1) {
                guard let self, !Task.isCancelled else { return false }
                self.remaining = second
                self.tick(second)
                do { try await sleep(.seconds(1)) } catch { return false }
            }
            return !Task.isCancelled
        }
        self.task = task
        let finished = await task.value
        if self.task == task {
            remaining = nil
            self.task = nil
        }
        return finished
    }

    func cancel() {
        task?.cancel()
        task = nil
        remaining = nil
    }
}
