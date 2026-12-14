//
//  BreakMode.swift
//  CreatorOS
//
//  A break from the app's nudges, for a number of days the creator picks.
//  While it's on, due-date reminders aren't scheduled for break days, the
//  Producer's standup leaves out what's due and what's stuck, and the
//  filming buffer doesn't nudge. Home shows a quiet "On a break until…"
//  banner. Nothing is lost: everything picks up on the day it ends.
//
//  Kept on this iPhone (like reminders, which it pauses). It ends on its
//  own at midnight on the return day; nothing needs to run then.
//

import Foundation
import Observation

@Observable
@MainActor
final class BreakMode {

    static let shared = BreakMode()

    static let untilKey = "breakUntil"
    /// Lengths offered in Settings, in days.
    static let dayOptions = [1, 2, 3, 5, 7, 14, 30]
    static let defaultDays = 7

    private let defaults: UserDefaults
    /// The stored return day. Kept even once past, so `until` can treat it
    /// as over without a write.
    private var storedUntil: Date?

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        storedUntil = defaults.object(forKey: Self.untilKey) as? Date
    }

    /// The start of the day the break ends (the creator is back), or nil
    /// when there's no break on.
    func until(now: Date = .now) -> Date? {
        guard let storedUntil, storedUntil > now else { return nil }
        return storedUntil
    }

    var until: Date? { until() }

    func isOnBreak(now: Date = .now) -> Bool { until(now: now) != nil }

    var isOnBreak: Bool { isOnBreak() }

    func start(days: Int, now: Date = .now, calendar: Calendar = .current) {
        set(Self.returnDay(afterDays: days, from: now, calendar: calendar))
    }

    func end() { set(nil) }

    private func set(_ date: Date?) {
        storedUntil = date
        if let date { defaults.set(date, forKey: Self.untilKey) } else { defaults.removeObject(forKey: Self.untilKey) }
    }

    /// A break of `days` days starting today ends at the start of the day
    /// `days` days from now: a 1-day break is today only.
    nonisolated static func returnDay(afterDays days: Int, from now: Date, calendar: Calendar = .current) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: max(1, days), to: today) ?? today
    }

    /// "Tuesday, December 16": the day the creator is back.
    nonisolated static func label(for returnDay: Date) -> String {
        returnDay.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    /// The last day of the break, for "until" wording: a break whose return
    /// day is Tuesday lasts until Monday.
    nonisolated static func lastDay(before returnDay: Date, calendar: Calendar = .current) -> Date {
        calendar.date(byAdding: .day, value: -1, to: returnDay) ?? returnDay
    }
}
