//
//  PipelineSchedule.swift
//  CreatorOS
//
//  The Pipeline's rules (prompt 55), pure so they're tested without a
//  screen:
//  - the Schedule: every dated video in date order, grouped Overdue, This
//    Week, Next Week and Later, then No Date, counted in calendar days and
//    the creator's own weeks;
//  - how many videos sit at each stage;
//  - what a card is missing, in a few words from NextStep;
//  - where a dragged card near a column's edge pages the board.
//

import Foundation

nonisolated enum PipelineSchedule {

    // MARK: Groups

    enum Group: String, CaseIterable, Identifiable, Sendable {
        case overdue, thisWeek, nextWeek, later, noDate

        var id: String { rawValue }

        var title: String {
            switch self {
            case .overdue: "Overdue"
            case .thisWeek: "This Week"
            case .nextWeek: "Next Week"
            case .later: "Later"
            case .noDate: "No Date"
            }
        }
    }

    struct Section: Identifiable, Hashable, Sendable {
        let group: Group
        let items: [ContentItem]
        var id: Group { group }
    }

    /// Which group a due date falls in.
    /// - Overdue: a day before today. Today itself is never overdue, at
    ///   any hour.
    /// - This Week: from today to the end of the calendar week (the week
    ///   starts on the creator's own first weekday).
    /// - Next Week: the calendar week after that.
    /// - Later: after next week.
    static func group(for due: Date?, now: Date = .now, calendar: Calendar = .current) -> Group {
        guard let due else { return .noDate }
        let today = calendar.startOfDay(for: now)
        if calendar.startOfDay(for: due) < today { return .overdue }
        guard let thisWeek = calendar.dateInterval(of: .weekOfYear, for: now) else { return .later }
        if due < thisWeek.end { return .thisWeek }
        let nextWeekEnd = calendar.date(byAdding: .weekOfYear, value: 1, to: thisWeek.end) ?? thisWeek.end
        return due < nextWeekEnd ? .nextWeek : .later
    }

    /// Every video still in progress, grouped, soonest first; videos with
    /// no date by title. Published videos stay on the Board: a schedule is
    /// what's still to come. Groups with nothing in them are left out.
    static func sections(_ items: [ContentItem], now: Date = .now, calendar: Calendar = .current) -> [Section] {
        let open = items.filter { $0.status != .published }
        let grouped = Dictionary(grouping: open) { group(for: $0.dueDate, now: now, calendar: calendar) }
        return Group.allCases.compactMap { group in
            guard let items = grouped[group], !items.isEmpty else { return nil }
            return Section(group: group, items: items.sorted(by: inOrder))
        }
    }

    /// By due date, then title; undated ones by title.
    static func inOrder(_ a: ContentItem, _ b: ContentItem) -> Bool {
        switch (a.dueDate, b.dueDate) {
        case let (x?, y?) where x != y: x < y
        case (.some, nil): true
        case (nil, .some): false
        default: a.title.localizedStandardCompare(b.title) == .orderedAscending
        }
    }

    // MARK: Counts

    /// How many videos sit at each stage; every stage is present, at 0 if
    /// it's empty.
    static func counts(_ items: [ContentItem]) -> [PipelineStatus: Int] {
        var counts = Dictionary(uniqueKeysWithValues: PipelineStatus.allCases.map { ($0, 0) })
        for item in items { counts[item.status, default: 0] += 1 }
        return counts
    }

    // MARK: What's missing

    /// The step in a few words, for a card ("Needs an intro"). Nil once
    /// the video is published.
    static func missing(_ step: NextStep?) -> String? {
        guard let step else { return nil }
        return switch step {
        case .startScript: "Needs a script"
        case .finish(let section):
            switch section {
            case .hook: "Needs a hook"
            case .intro: "Needs an intro"
            case .body: "Needs the main part"
            case .outro: "Needs an outro"
            }
        case .planShots: "Needs a shot list"
        case .startFilming: "Ready to film"
        case .moveToEditing: "Filmed, ready to edit"
        case .markPublished: "Ready to publish"
        }
    }

    // MARK: Dragging near an edge

    /// Where the board should page while a dragged card is over `column`,
    /// at `x` across a column `width` wide, with `current` on screen.
    /// - Over a neighbouring column peeking in: that column.
    /// - Near the shown column's leading edge: the stage before it.
    /// - Near its trailing edge: the stage after it.
    /// - Anywhere else: nil, stay.
    static func pageTarget(
        over column: PipelineStatus, x: Double, width: Double,
        current: PipelineStatus, edge: Double
    ) -> PipelineStatus? {
        if column != current { return column }
        if x < edge { return neighbour(of: current, by: -1) }
        if x > width - edge { return neighbour(of: current, by: 1) }
        return nil
    }

    static func neighbour(of stage: PipelineStatus, by offset: Int) -> PipelineStatus? {
        let stages = PipelineStatus.allCases
        guard let index = stages.firstIndex(of: stage) else { return nil }
        let target = index + offset
        return stages.indices.contains(target) ? stages[target] : nil
    }
}
