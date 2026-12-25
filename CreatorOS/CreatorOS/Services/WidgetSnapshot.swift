//
//  WidgetSnapshot.swift
//  CreatorOS
//
//  What the widgets show: Home's next video (its title, stage, due date
//  and next step) and how many videos are ready to film against the
//  creator's target. The app writes it to the App Group container whenever
//  it refreshes (WidgetSync.swift); the widgets only read it. Widgets can't
//  sign in or call the API themselves.
//
//  Built into both targets: CreatorOS and CreatorOSWidgetExtension.
//

import Foundation

nonisolated struct WidgetSnapshot: Codable, Hashable, Sendable {

    /// Whose videos these are, so the widget can say so.
    enum Source: String, Codable, Hashable, Sendable {
        /// Signed in: the account's videos.
        case account
        /// Signed out: kept on this iPhone (next to the sample videos).
        case device
        /// The widget gallery's example, before the app has written anything.
        case sample
    }

    /// Home's hero: the video to work on next.
    struct Video: Codable, Hashable, Sendable {
        let title: String
        let stage: PipelineStatus
        let dueDate: Date?
        /// "Finish the Hook", from NextStep. Nil once there's nothing to do.
        let nextStep: String?
        let nextStepSymbol: String?
        /// Where tapping goes: the room, or the idea when there's no room yet.
        let roomID: String?
        let ideaID: String?
    }

    /// Videos ready to film against the creator's target (FilmingBuffer).
    struct Ready: Codable, Hashable, Sendable {
        let count: Int
        let target: Int
    }

    /// Nil with nothing in progress.
    var video: Video?
    var ready: Ready
    var source: Source
    var updatedAt: Date

    /// Same content, ignoring when it was written.
    func hasSameContent(as other: WidgetSnapshot) -> Bool {
        video == other.video && ready == other.ready && source == other.source
    }

    /// Where tapping the widget goes: the video's room (or idea), else
    /// quick capture so an empty widget still starts something.
    var link: URL {
        // The gallery's sample isn't a real video: open the app.
        guard source != .sample else { return WidgetLink.url(.home) }
        guard let video else { return WidgetLink.url(.capture) }
        if let roomID = video.roomID { return WidgetLink.url(.room(id: roomID, title: video.title)) }
        if let ideaID = video.ideaID { return WidgetLink.url(.idea(id: ideaID)) }
        return WidgetLink.url(.home)
    }
}

// MARK: - Due dates, in words

nonisolated enum WidgetDue {

    /// "Due today", "Due tomorrow", "Due in 3 days", "2 days overdue",
    /// "No due date". Counted in calendar days from `now`.
    static func text(_ dueDate: Date?, now: Date) -> String {
        guard let dueDate else { return "No due date" }
        let days = DueDate.days(until: dueDate, from: now)
        switch days {
        case 0: return "Due today"
        case 1: return "Due tomorrow"
        case let days where days < 0: return "\(-days) \(days == -1 ? "day" : "days") overdue"
        default: return "Due in \(days) days"
        }
    }

    static func isOverdue(_ dueDate: Date?, now: Date) -> Bool {
        dueDate.map { DueDate.days(until: $0, from: now) < 0 } ?? false
    }

    /// The Lock Screen's one line: the due date first, then the title.
    static func inline(_ video: WidgetSnapshot.Video?, now: Date) -> String {
        guard let video else { return "Nothing in progress" }
        guard video.dueDate != nil else { return video.title }
        return "\(text(video.dueDate, now: now)) · \(video.title)"
    }
}

// MARK: - Links into the app

/// The widget's links, and the app's reading of them. Kept in one place so
/// the two can't drift apart.
nonisolated enum WidgetLink {
    static let scheme = "creatoros"

    enum Destination: Hashable, Sendable {
        case room(id: String, title: String)
        case idea(id: String)
        case capture
        case home
    }

    static func url(_ destination: Destination) -> URL {
        var components = URLComponents()
        components.scheme = scheme
        switch destination {
        case .room(let id, let title):
            components.host = "room"
            components.path = "/" + id
            components.queryItems = [URLQueryItem(name: "title", value: title)]
        case .idea(let id):
            components.host = "idea"
            components.path = "/" + id
        case .capture:
            components.host = "capture"
        case .home:
            components.host = "home"
        }
        return components.url ?? URL(string: "\(scheme)://home")!
    }

    /// Nil for anything that isn't a widget link (the sign-in callback
    /// shares the scheme).
    static func destination(from url: URL) -> Destination? {
        guard url.scheme == scheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        let id = String(components.path.dropFirst())
        switch components.host {
        case "room" where !id.isEmpty:
            let title = components.queryItems?.first { $0.name == "title" }?.value ?? ""
            return .room(id: id, title: title)
        case "idea" where !id.isEmpty:
            return .idea(id: id)
        case "capture":
            return .capture
        case "home":
            return .home
        default:
            return nil
        }
    }
}

// MARK: - Store

nonisolated enum WidgetSnapshotStore {
    static var fileURL: URL? {
        AppGroup.containerURL?.appending(path: "widget-snapshot-v2.json")
    }

    /// False on builds without the App Group (see AppGroup.swift).
    static var isAvailable: Bool { fileURL != nil }

    static func read() -> WidgetSnapshot? {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    static func write(_ snapshot: WidgetSnapshot) throws {
        guard let fileURL else { return }
        try encoder.encode(snapshot).write(to: fileURL, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
