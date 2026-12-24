//
//  IdeaBoard.swift
//  CreatorOS
//
//  The Ideas tab's rules (prompt 54): where each idea's video is (its
//  Stage), search over titles, notes and series, the filters and sorts,
//  the sections (unfiled ideas, then each series with its progress), a
//  series' episodes in order, and pulling a pasted link out of the
//  capture field. Pure, so it's tested without a screen.
//

import Foundation

nonisolated struct IdeaBoard: Sendable {

    // MARK: Choices

    enum Sort: String, CaseIterable, Identifiable, Sendable {
        case newest, title
        var id: String { rawValue }
        var label: String {
            switch self {
            case .newest: "Newest"
            case .title: "Title"
            }
        }
    }

    /// How far the video has got.
    enum Progress: String, CaseIterable, Identifiable, Sendable {
        case all, notStarted, inProgress
        var id: String { rawValue }
        var label: String {
            switch self {
            case .all: "All Ideas"
            case .notStarted: "Not Started"
            case .inProgress: "In Progress"
            }
        }

        func includes(_ stage: PipelineStatus) -> Bool {
            switch self {
            case .all: true
            // Still just an idea.
            case .notStarted: stage == .idea
            // Scripted, filming or editing: started, not yet out.
            case .inProgress: stage != .idea && stage != .published
            }
        }
    }

    /// Which series to show.
    enum SeriesFilter: Hashable, Sendable {
        case any
        case none
        case series(Series.ID)
    }

    // MARK: What's shown

    struct Item: Identifiable, Hashable, Sendable {
        let idea: Idea
        let stage: PipelineStatus
        let series: Series?

        var id: Idea.ID { idea.id }

        /// "30-Day Challenges · Ep 3", or nil outside a series.
        var seriesLabel: String? {
            guard let series else { return nil }
            guard let episode = idea.episodeNumber else { return series.title }
            return "\(series.title) · Ep \(episode)"
        }

        /// The first line of the notes with words in it.
        var notesLine: String? {
            idea.notes?
                .split(whereSeparator: \.isNewline)
                .lazy
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .first { !$0.isEmpty }
        }
    }

    /// How far a series has got.
    struct SeriesProgress: Hashable, Sendable {
        let published: Int
        let total: Int
        /// "4 of 10 published".
        var label: String { "\(published) of \(total) published" }
    }

    struct Section: Identifiable, Hashable, Sendable {
        /// Nil for ideas in no series.
        let series: Series?
        let items: [Item]
        /// Over every episode in the series, not only the ones shown.
        let progress: SeriesProgress?

        var id: String { series?.id ?? "unfiled" }
    }

    let items: [Item]
    let series: [Series]

    init(ideas: [Idea], series: [Series], cards: [ContentItem], rooms: [VideoRoom]) {
        let seriesByID = Dictionary(series.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        self.series = series
        items = ideas.map { idea in
            Item(
                idea: idea,
                stage: Self.stage(of: idea.id, cards: cards, rooms: rooms),
                series: idea.seriesId.flatMap { seriesByID[$0] }
            )
        }
    }

    // MARK: Rules

    /// The idea's card says where the video is; without one, its room;
    /// without either, it's still an idea.
    static func stage(of ideaID: Idea.ID, cards: [ContentItem], rooms: [VideoRoom]) -> PipelineStatus {
        if let card = TeamDesk.existingCard(forIdea: ideaID, in: cards, rooms: rooms) { return card.status }
        return rooms.first { $0.ideaID == ideaID }?.stage ?? .idea
    }

    /// Search, filters and sort, then grouped: ideas in no series first,
    /// then each series by title.
    func sections(
        matching query: String = "",
        progress: Progress = .all,
        series filter: SeriesFilter = .any,
        sortedBy sort: Sort = .newest
    ) -> [Section] {
        let shown = Self.sorted(
            items.filter { Self.matches($0, query: query) && progress.includes($0.stage) && Self.matches($0, series: filter) },
            by: sort
        )
        var sections: [Section] = []
        let unfiled = shown.filter { $0.series == nil }
        if !unfiled.isEmpty {
            sections.append(Section(series: nil, items: unfiled, progress: nil))
        }
        let titled = series.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        for one in titled {
            let inSeries = shown.filter { $0.series?.id == one.id }
            guard !inSeries.isEmpty else { continue }
            sections.append(Section(series: one, items: inSeries, progress: self.progress(of: one.id)))
        }
        return sections
    }

    /// Published episodes out of every idea in the series.
    func progress(of seriesID: Series.ID) -> SeriesProgress {
        let episodes = items.filter { $0.series?.id == seriesID }
        return SeriesProgress(published: episodes.filter { $0.stage == .published }.count, total: episodes.count)
    }

    /// A series' episodes in order: by episode number, then unnumbered ones
    /// oldest first.
    func episodes(of seriesID: Series.ID) -> [Item] {
        items.filter { $0.series?.id == seriesID }.sorted { a, b in
            switch (a.idea.episodeNumber, b.idea.episodeNumber) {
            case let (x?, y?) where x != y: return x < y
            case (.some, .none): return true
            case (.none, .some): return false
            default: return a.idea.createdAt != b.idea.createdAt ? a.idea.createdAt < b.idea.createdAt : a.id < b.id
            }
        }
    }

    // MARK: Matching

    /// Title, notes and series, ignoring case and accents.
    static func matches(_ item: Item, query: String) -> Bool {
        let folded = ScriptLibrary.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !folded.isEmpty else { return true }
        return [item.idea.title, item.idea.notes ?? "", item.series?.title ?? ""]
            .contains { ScriptLibrary.fold($0).contains(folded) }
    }

    static func matches(_ item: Item, series filter: SeriesFilter) -> Bool {
        switch filter {
        case .any: true
        case .none: item.series == nil
        case .series(let id): item.series?.id == id
        }
    }

    static func sorted(_ items: [Item], by sort: Sort) -> [Item] {
        items.sorted { a, b in
            switch sort {
            case .newest:
                return newerFirst(a, b)
            case .title:
                let order = a.idea.title.localizedStandardCompare(b.idea.title)
                return order == .orderedSame ? newerFirst(a, b) : order == .orderedAscending
            }
        }
    }

    private static func newerFirst(_ a: Item, _ b: Item) -> Bool {
        a.idea.createdAt != b.idea.createdAt ? a.idea.createdAt > b.idea.createdAt : a.id < b.id
    }
}

// MARK: - Capture

/// What was typed or pasted into the capture field: the words are the
/// title, and a link becomes a research note on the video's room.
nonisolated enum CaptureText {
    struct Parts: Equatable {
        let title: String
        let link: URL?
    }

    /// Takes the first web link out of the text. The rest, with its
    /// spacing tidied, is the title.
    static func split(_ text: String) -> Parts {
        guard let link = firstLink(in: text) else {
            return Parts(title: text, link: nil)
        }
        var rest = text
        if let range = rest.range(of: link.text) {
            rest.removeSubrange(range)
        }
        // Words only: a dash or colon left standing where the link was goes too.
        let separators: Set<Substring> = ["-", "–", "—", ":", "|", "·"]
        let title = rest
            .split(whereSeparator: \.isWhitespace)
            .filter { !separators.contains($0) }
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " -–—:|·"))
        return Parts(title: title, link: link.url)
    }

    /// How long the field must hold still before a link in it is taken. A
    /// paste holds still; a link being typed keeps changing. Taking it
    /// mid-typing would save "https://yout" and drop the rest.
    static let settle: Duration = .milliseconds(450)

    /// A space after a link means it's finished: take it at once. (Return
    /// takes it too, in `capture()`.)
    static func isLinkFinished(_ text: String) -> Bool {
        text.last?.isWhitespace == true && split(text).link != nil
    }

    /// "youtube.com" for the chip, without "www.".
    static func label(for link: URL) -> String {
        let host = link.host() ?? link.absoluteString
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private static func firstLink(in text: String) -> (url: URL, text: String)? {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        for match in detector.matches(in: text, range: range) {
            guard let url = match.url, let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https",
                  let matched = Range(match.range, in: text) else { continue }
            return (url, String(text[matched]))
        }
        return nil
    }
}
