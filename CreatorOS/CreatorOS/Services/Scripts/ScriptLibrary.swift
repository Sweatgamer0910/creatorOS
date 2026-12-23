//
//  ScriptLibrary.swift
//  CreatorOS
//
//  The Scripts tab as a library: every script with its card, grouped into
//  Writing, Ready and Filmed, sorted the way the creator chose, and
//  searchable across the title and all four sections. Built once per load;
//  the search text is folded up front so each keystroke is a plain scan.
//

import Foundation

nonisolated struct ScriptLibrary: Sendable {

    // MARK: Groups

    enum Group: Int, CaseIterable, Identifiable, Sendable {
        /// Something still to write or mark complete.
        case writing
        /// Every section with writing in it is marked complete.
        case ready
        /// Its card has moved past Filming (Editing or Published).
        case filmed

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .writing: "Writing"
            case .ready: "Ready"
            case .filmed: "Filmed"
            }
        }
    }

    enum Sort: String, CaseIterable, Identifiable, Sendable {
        case lastEdited, dueDate, title

        var id: String { rawValue }

        var label: String {
            switch self {
            case .lastEdited: "Last Edited"
            case .dueDate: "Due Date"
            case .title: "Title"
            }
        }
    }

    /// One script with what the row needs about its video.
    struct Item: Identifiable, Hashable, Sendable {
        let script: Script
        /// The Pipeline card for this script's video, if there is one.
        let card: ContentItem?
        let group: Group

        var id: Script.ID { script.id }
        /// The card's stage. A script without a card is at Scripted.
        var stage: PipelineStatus { card?.status ?? .scripted }
        var dueDate: Date? { card?.dueDate }
    }

    /// Where a search matched: the title, or a line in one section.
    struct Match: Hashable, Sendable {
        /// Nil when the title matched.
        let section: ScriptSection?
        /// The matching line, shortened around the match.
        let excerpt: String?
    }

    struct Section: Identifiable, Hashable, Sendable {
        let group: Group
        let items: [Item]
        var id: Group { group }
    }

    let items: [Item]
    private let index: [Script.ID: IndexEntry]

    init(scripts: [Script], cards: [ContentItem], rooms: [VideoRoom]) {
        let links = Links(cards: cards, rooms: rooms)
        items = scripts.map { script in
            let card = links.card(for: script)
            return Item(script: script, card: card, group: Self.group(for: script, card: card))
        }
        index = Dictionary(scripts.map { ($0.id, IndexEntry($0)) }, uniquingKeysWith: { first, _ in first })
    }

    // MARK: Rules

    static func group(for script: Script, card: ContentItem?) -> Group {
        if let card, card.status == .editing || card.status == .published { return .filmed }
        return isReady(script) ? .ready : .writing
    }

    /// Ready when at least one section has writing and every section that
    /// has writing is marked complete. Empty sections don't hold it back.
    static func isReady(_ script: Script) -> Bool {
        let written = ScriptSection.allCases.filter {
            !script[keyPath: $0.text].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        return !written.isEmpty && written.allSatisfy { script[keyPath: $0.isComplete] }
    }

    /// The hook's first line with words in it, for the row.
    static func firstLine(of text: String) -> String? {
        text.split(whereSeparator: \.isNewline)
            .lazy
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty }
    }

    // MARK: Showing

    /// The groups to show, in order, without empty ones. With a query,
    /// only matching scripts.
    func sections(sortedBy sort: Sort, matching query: String = "") -> [Section] {
        let folded = Self.fold(query.trimmingCharacters(in: .whitespacesAndNewlines))
        let shown = folded.isEmpty ? items : items.filter { index[$0.id]?.matches(folded) == true }
        let sorted = Self.sorted(shown, by: sort)
        return Group.allCases.compactMap { group in
            let inGroup = sorted.filter { $0.group == group }
            return inGroup.isEmpty ? nil : Section(group: group, items: inGroup)
        }
    }

    /// Where a script matched the query; nil without a query or a match.
    func match(for id: Script.ID, query: String) -> Match? {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let folded = Self.fold(trimmed)
        guard !folded.isEmpty, let entry = index[id] else { return nil }
        return entry.match(folded, query: trimmed)
    }

    static func sorted(_ items: [Item], by sort: Sort) -> [Item] {
        items.sorted { a, b in
            switch sort {
            case .lastEdited:
                return newerFirst(a, b)
            case .title:
                let order = a.script.title.localizedStandardCompare(b.script.title)
                return order == .orderedSame ? newerFirst(a, b) : order == .orderedAscending
            case .dueDate:
                // Soonest due first; scripts without a due date after them.
                switch (a.dueDate, b.dueDate) {
                case let (x?, y?) where x != y: return x < y
                case (.some, .none): return true
                case (.none, .some): return false
                default: return newerFirst(a, b)
                }
            }
        }
    }

    private static func newerFirst(_ a: Item, _ b: Item) -> Bool {
        a.script.updatedAt != b.script.updatedAt ? a.script.updatedAt > b.script.updatedAt : a.id < b.id
    }

    /// Case, accent and width don't matter: "cafe" finds "Café".
    static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    /// The line around a match, so a long paragraph still shows the words
    /// that matched. About `width` characters, with "…" where it's cut.
    static func excerpt(_ line: String, around query: String, width: Int = 90) -> String {
        let line = line.trimmingCharacters(in: .whitespaces)
        guard line.count > width,
              let range = line.range(of: query, options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive])
        else { return line.count > width ? String(line.prefix(width)) + "…" : line }
        let lead = width / 3
        let matchStart = line.distance(from: line.startIndex, to: range.lowerBound)
        let start = max(0, min(matchStart - lead, line.count - width))
        var startIndex = line.index(line.startIndex, offsetBy: start)
        // Begin on a word, not halfway through one.
        if start > 0, let space = line[startIndex..<range.lowerBound].firstIndex(of: " ") {
            startIndex = line.index(after: space)
        }
        let endIndex = line.index(startIndex, offsetBy: width, limitedBy: line.endIndex) ?? line.endIndex
        let body = line[startIndex..<endIndex].trimmingCharacters(in: .whitespaces)
        return (startIndex > line.startIndex ? "…" : "") + body + (endIndex < line.endIndex ? "…" : "")
    }
}

// MARK: - Links

/// Which card belongs to a script: the card linked to it, else the card of
/// its room, else the card for the same idea.
private nonisolated struct Links {
    private let byScript: [Script.ID: ContentItem]
    private let byID: [ContentItem.ID: ContentItem]
    private let byIdea: [Idea.ID: ContentItem]
    private let roomCardByScript: [Script.ID: ContentItem.ID]
    private let roomCardByIdea: [Idea.ID: ContentItem.ID]

    init(cards: [ContentItem], rooms: [VideoRoom]) {
        func first<Key: Hashable, Value>(_ pairs: [(Key, Value)]) -> [Key: Value] {
            Dictionary(pairs, uniquingKeysWith: { first, _ in first })
        }
        byScript = first(cards.compactMap { card in card.scriptId.map { ($0, card) } })
        byID = first(cards.map { ($0.id, $0) })
        byIdea = first(cards.compactMap { card in card.ideaId.map { ($0, card) } })
        roomCardByScript = first(rooms.compactMap { room in
            guard let script = room.scriptID, let card = room.contentItemID else { return nil }
            return (script, card)
        })
        roomCardByIdea = first(rooms.compactMap { room in
            guard let idea = room.ideaID, let card = room.contentItemID else { return nil }
            return (idea, card)
        })
    }

    func card(for script: Script) -> ContentItem? {
        if let card = byScript[script.id] { return card }
        if let id = roomCardByScript[script.id], let card = byID[id] { return card }
        guard let idea = script.ideaId else { return nil }
        if let id = roomCardByIdea[idea], let card = byID[id] { return card }
        return byIdea[idea]
    }
}

// MARK: - Search index

/// A script's searchable text, folded once.
private nonisolated struct IndexEntry: Sendable {
    let title: String
    let sections: [(section: ScriptSection, folded: String, original: String)]

    init(_ script: Script) {
        title = ScriptLibrary.fold(script.title)
        sections = ScriptSection.allCases.compactMap { section in
            let text = script[keyPath: section.text]
            return text.isEmpty ? nil : (section, ScriptLibrary.fold(text), text)
        }
    }

    func matches(_ folded: String) -> Bool {
        title.contains(folded) || sections.contains { $0.folded.contains(folded) }
    }

    /// The title first; otherwise the first section and line that match.
    func match(_ folded: String, query: String) -> ScriptLibrary.Match? {
        if title.contains(folded) { return ScriptLibrary.Match(section: nil, excerpt: nil) }
        for entry in sections where entry.folded.contains(folded) {
            let line = entry.original
                .split(whereSeparator: \.isNewline)
                .first { ScriptLibrary.fold(String($0)).contains(folded) }
                .map(String.init) ?? entry.original
            return ScriptLibrary.Match(section: entry.section, excerpt: ScriptLibrary.excerpt(line, around: query))
        }
        return nil
    }
}
