//
//  DueDate.swift
//  CreatorOS
//
//  Due dates in words, counted in calendar days.
//  Shared with the widget extension.
//

import Foundation

/// "Due tomorrow", "Overdue by 2 days", counted in calendar days.
nonisolated enum DueDate {
    static func days(until date: Date, from now: Date = .now) -> Int {
        let calendar = Calendar.current
        return calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
    }

    static func isOverdue(_ date: Date, now: Date = .now) -> Bool {
        days(until: date, from: now) < 0
    }

    // MARK: Storing a day

    /// The hour a due date is stored at. Noon on the chosen day keeps the
    /// same calendar day when the creator's time zone or daylight saving
    /// shifts the clock by a few hours (midnight would slip to the day
    /// before).
    static let storedHour = 12

    /// The chosen calendar day at 12:00 in the creator's time zone.
    static func storedDate(forDay day: Date, calendar: Calendar = .current) -> Date {
        var components = calendar.dateComponents([.year, .month, .day], from: day)
        components.hour = storedHour
        components.minute = 0
        components.second = 0
        return calendar.date(from: components) ?? day
    }

    // MARK: Quick choices

    enum QuickChoice: String, CaseIterable, Identifiable, Sendable {
        case tomorrow, thisWeekend, nextWeek

        var id: Self { self }

        var title: String {
            switch self {
            case .tomorrow: "Tomorrow"
            case .thisWeekend: "This Weekend"
            case .nextWeek: "Next Week"
            }
        }

        /// The day this choice means, stored at noon:
        /// - Tomorrow: the next calendar day.
        /// - This Weekend: the coming Saturday, or today if it's already
        ///   the weekend.
        /// - Next Week: the first working day after the coming weekend
        ///   (Monday in most regions). Not the calendar's first weekday:
        ///   where weeks start on Sunday that would be the day after
        ///   This Weekend.
        func day(from now: Date = .now, calendar: Calendar = .current) -> Date {
            let today = calendar.startOfDay(for: now)
            let day: Date = switch self {
            case .tomorrow:
                calendar.date(byAdding: .day, value: 1, to: today) ?? today
            case .thisWeekend:
                calendar.isDateInWeekend(today)
                    ? today
                    : calendar.nextWeekend(startingAfter: today)?.start ?? today
            case .nextWeek:
                // A weekend interval ends at the start of the day after it.
                (calendar.isDateInWeekend(today)
                    ? calendar.dateIntervalOfWeekend(containing: today)?.end
                    : calendar.nextWeekend(startingAfter: today)?.end)
                    ?? calendar.date(byAdding: .day, value: 7, to: today) ?? today
            }
            return DueDate.storedDate(forDay: day, calendar: calendar)
        }
    }

    static func relative(_ date: Date, now: Date = .now) -> String {
        switch days(until: date, from: now) {
        case 0: "Due today"
        case 1: "Due tomorrow"
        case -1: "Overdue by 1 day"
        case let days where days < 0: "Overdue by \(-days) days"
        case let days: "Due in \(days) days"
        }
    }
}
