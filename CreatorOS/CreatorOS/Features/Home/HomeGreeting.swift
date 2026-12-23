//
//  HomeGreeting.swift
//  CreatorOS
//
//  Home's title: today's date in words, and above it a short greeting
//  with the creator's first name when GET /me has one. Pure, so it's
//  tested without a view.
//

import Foundation

enum HomeGreeting {

    /// "Tuesday, December 22": the large title.
    static func title(for date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.wide).day())
    }

    /// "Tuesday, Dec 22": the large title when the full one won't fit.
    static func mediumTitle(for date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide).month(.abbreviated).day())
    }

    /// "Tue, Dec 22": the bar's title once scrolled, where space is short.
    static func shortTitle(for date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
    }

    /// "Good evening, Sam", or nil without a name.
    static func line(name: String?, at date: Date, calendar: Calendar = .current) -> String? {
        guard let first = firstName(name) else { return nil }
        return "\(salutation(at: date, calendar: calendar)), \(first)"
    }

    /// Morning until noon, afternoon until 5 pm, evening after. Before
    /// 5 am it's still the evening before.
    static func salutation(at date: Date, calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 5..<12: "Good morning"
        case 12..<17: "Good afternoon"
        default: "Good evening"
        }
    }

    /// The first word of the account's name. Nil for a blank name.
    static func firstName(_ name: String?) -> String? {
        name?
            .split(whereSeparator: \.isWhitespace)
            .first
            .map(String.init)
    }
}
