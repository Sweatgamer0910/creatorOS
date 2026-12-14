//
//  ProducerRetro.swift
//  CreatorOS
//
//  A week after a video moves to Published, the Producer asks three short
//  questions: what worked, what to change, how filming felt. The questions
//  are fixed text (no model call, so it works on every iPhone), and the
//  answers are saved to Channel Memory as the creator's own notes.
//
//  Pipeline items don't carry the day they were published, so this
//  remembers it on this iPhone: YouTube's publish date when the channel is
//  connected and the video is linked, otherwise the first time the app saw
//  the video in Published (or its last server change, if that's earlier).
//

import Foundation

nonisolated enum ProducerRetro {

    /// Days after publishing before the Producer asks.
    static let daysAfter = 7
    /// Past this, the moment has gone; the Producer doesn't ask about old
    /// videos (say, everything already published on first launch).
    static let askUntilDays = 30

    // MARK: Questions

    enum Question: String, CaseIterable, Identifiable, Hashable, Sendable {
        case worked, change, filming

        var id: Self { self }

        var prompt: String {
            switch self {
            case .worked: "What worked?"
            case .change: "What would you change next time?"
            case .filming: "How did filming feel?"
            }
        }

        var placeholder: String {
            switch self {
            case .worked: "The cold open, the pacing in the middle…"
            case .change: "Shorter intro, one less tangent…"
            case .filming: "Easy, rushed, too many retakes…"
            }
        }

        /// How the answer reads in Channel Memory.
        func note(_ answer: String, title: String) -> String {
            let label = switch self {
            case .worked: "what worked"
            case .change: "next time"
            case .filming: "filming"
            }
            return "\u{201C}\(title)\u{201D}, \(label): \(answer)"
        }
    }

    /// The creator's answers as Channel Memory entries, written by them.
    /// Blank answers are left out.
    static func entries(for answers: [Question: String], title: String) -> [NewMemoryEntry] {
        Question.allCases.compactMap { question in
            let answer = answers[question]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !answer.isEmpty else { return nil }
            return NewMemoryEntry(category: .lesson, text: question.note(answer, title: title), source: .you)
        }
    }

    // MARK: Which video

    /// A published video the Producer may ask about.
    struct Video: Identifiable, Hashable, Sendable {
        /// "item:<id>" or "room:<id>", for the log.
        let id: String
        let title: String
        let publishedOn: Date
        var roomID: VideoRoom.ID?
    }

    /// Every published video: Pipeline cards, plus rooms in Published that
    /// have no card. Dates come from the log (recorded as needed). Seen for
    /// the first time, a video counts from its last server change if that's
    /// earlier (usually the move to Published), so videos published long
    /// before the app was installed aren't asked about.
    @MainActor
    static func publishedVideos(
        items: [ContentItem],
        rooms: [VideoRoom],
        youtube: [PublishedVideo],
        log: PublishLog,
        now: Date = .now
    ) -> [Video] {
        var videos: [Video] = []
        var roomsWithCards: Set<VideoRoom.ID> = []
        for item in items {
            let room = ProducerStandup.room(for: item, in: rooms)
            if let room { roomsWithCards.insert(room.id) }
            guard item.status == .published else { continue }
            let key = "item:\(item.id)"
            let known = youtube.first { $0.contentItemID == item.id }?.publishedAt
            let date = log.publishedOn(key, youtube: known, firstSeen: min(now, item.updatedAt ?? now))
            videos.append(Video(id: key, title: item.title, publishedOn: date, roomID: room?.id))
        }
        for room in rooms where room.stage == .published && !roomsWithCards.contains(room.id) {
            let key = "room:\(room.id)"
            let date = log.publishedOn(key, youtube: nil, firstSeen: min(now, room.updatedAt))
            videos.append(Video(id: key, title: room.title, publishedOn: date, roomID: room.id))
        }
        return videos
    }

    /// The one video to ask about now: published 7 to 30 days ago, not yet
    /// answered or skipped, the most recent first. Nil if none.
    static func due(
        in videos: [Video],
        answered: Set<String>,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Video? {
        videos
            .filter { !answered.contains($0.id) }
            .filter { video in
                let days = calendar.dateComponents(
                    [.day], from: calendar.startOfDay(for: video.publishedOn), to: calendar.startOfDay(for: now)
                ).day ?? 0
                return days >= daysAfter && days <= askUntilDays
            }
            .max { $0.publishedOn < $1.publishedOn }
    }
}

/// When each video was published, and which ones the creator has already
/// answered or skipped. Kept on this iPhone.
@MainActor
final class PublishLog {

    static let shared = PublishLog()

    static let datesKey = "producerRetroPublishedOn"
    static let answeredKey = "producerRetroAnswered"

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    private var dates: [String: Double] {
        get { defaults.dictionary(forKey: Self.datesKey) as? [String: Double] ?? [:] }
        set { defaults.set(newValue, forKey: Self.datesKey) }
    }

    var answered: Set<String> {
        Set(defaults.stringArray(forKey: Self.answeredKey) ?? [])
    }

    /// YouTube's date wins whenever it's known. Otherwise the date recorded
    /// the first time the video was seen in Published, recorded now if this
    /// is that first time.
    func publishedOn(_ key: String, youtube: Date?, firstSeen: Date) -> Date {
        if let youtube {
            if dates[key] != youtube.timeIntervalSince1970 { dates[key] = youtube.timeIntervalSince1970 }
            return youtube
        }
        if let stored = dates[key] { return Date(timeIntervalSince1970: stored) }
        dates[key] = firstSeen.timeIntervalSince1970
        return firstSeen
    }

    /// Moved to Published in the app just now: that's the day, exactly.
    func recordMove(toPublished key: String, at date: Date = .now) {
        dates[key] = date.timeIntervalSince1970
    }

    /// Answered or skipped: the Producer won't ask about it again.
    func markAnswered(_ key: String) {
        var keys = answered
        keys.insert(key)
        defaults.set(Array(keys).sorted(), forKey: Self.answeredKey)
    }
}
