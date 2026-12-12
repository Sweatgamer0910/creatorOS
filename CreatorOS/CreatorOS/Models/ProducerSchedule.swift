//
//  ProducerSchedule.swift
//  CreatorOS
//
//  The Producer's rules for what's due: which pipeline videos count, which
//  one is next, and how a due-date reminder reads. Pure code, no model.
//  Home's standup, local reminders and the widget's "next video" all come
//  from here, so they never disagree.
//
//  Built into both targets: CreatorOS and CreatorOSWidgetExtension.
//

import Foundation

nonisolated enum ProducerSchedule {

    /// How far ahead the standup looks for due dates.
    static let lookAheadDays = 7

    /// Unpublished videos with a due date, soonest first (overdue first).
    static func dated(_ pipeline: [ContentItem]) -> [(item: ContentItem, due: Date)] {
        pipeline
            .compactMap { item in
                guard item.status != .published, let due = item.dueDate else { return nil }
                return (item, due)
            }
            .sorted { $0.due < $1.due }
    }

    /// What the standup lists as due: overdue, or due within the look-ahead.
    static func dueSoon(_ pipeline: [ContentItem], now: Date = .now) -> [(item: ContentItem, due: Date)] {
        dated(pipeline).filter { DueDate.days(until: $0.due, from: now) <= lookAheadDays }
    }

    /// The next video: the unpublished one due soonest, overdue first.
    /// Home's Next up card and the widget both show this one.
    static func nextVideo(in pipeline: [ContentItem]) -> ContentItem? {
        dated(pipeline).first?.item
    }

    // MARK: Reminders

    /// The reminder's title for a video due today, by what's left to do.
    static func reminderTitle(for item: ContentItem) -> String {
        switch item.status {
        case .idea, .scripted: "Due today: \(item.title)"
        case .filming: "Filming day: \(item.title)"
        case .editing: "Edit due today: \(item.title)"
        case .published: item.title
        }
    }

    /// The reminder's body: the stage, said plainly, and where tapping goes.
    static func reminderBody(for item: ContentItem, hasRoom: Bool) -> String {
        let place = hasRoom ? "Tap to open its room." : "Tap to see it in your Pipeline."
        return "From the Producer: still in \(item.status.label). \(place)"
    }
}
