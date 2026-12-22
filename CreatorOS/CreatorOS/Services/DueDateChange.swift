//
//  DueDateChange.swift
//  CreatorOS
//
//  The one way a due date is set, changed or removed, wherever the sheet
//  was opened from (a pipeline card, a Video Room, Home). It stores the
//  chosen day at noon in the creator's time zone, then brings everything
//  that reads due dates up to date: reminders and the widget. Home, the
//  Pipeline and rooms reload on their own when the store changes.
//

import Foundation

@MainActor
enum DueDateChange {

    /// Saves the day (nil removes the date). Works offline: the change
    /// is queued like any other edit.
    @discardableResult
    static func apply(day: Date?, to itemID: ContentItem.ID, api: any CreatorAPI) async throws -> ContentItem {
        let stored = day.map { DueDate.storedDate(forDay: $0) }
        let saved = try await api.setDueDate(id: resolvedID(itemID, in: api), to: stored)
        Haptics.success()
        await Reminders.shared.reschedule(using: api)
        await WidgetSync.refresh(using: api)
        return saved
    }
}
