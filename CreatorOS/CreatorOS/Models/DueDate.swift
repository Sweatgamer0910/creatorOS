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
