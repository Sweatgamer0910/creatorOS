//
//  NextStep.swift
//  CreatorOS
//
//  Home's one answer: which video is next, and the one real step that
//  moves it forward. Pure code over the creator's own records, no model
//  call and no score, so it's tested for every stage.
//
//  The video: the overdue or soonest dated one (the same one the widget
//  shows, ProducerSchedule), else the one changed most recently.
//
//  The step, by stage:
//  - Idea, Scripted, or Filming with no takes yet:
//    no script → Start Script; script not final → Finish the first open
//    section; no shot list → Plan the Shots; ready → Start Filming.
//    "Final" and "shot list" are FilmingBuffer's rules, so Home's hero and
//    the Ready to Film count always agree.
//  - Filming with takes → Move to Editing.
//  - Editing → Mark as Published.
//

import Foundation

nonisolated enum NextStep: Hashable, Sendable {
    case startScript
    /// The first section that isn't final yet.
    case finish(ScriptSection)
    case planShots
    case startFilming
    case moveToEditing
    case markPublished

    /// The button's title.
    var title: String {
        switch self {
        case .startScript: "Start Script"
        case .finish(let section): "Finish the \(section.title)"
        case .planShots: "Plan the Shots"
        case .startFilming: "Start Filming"
        case .moveToEditing: "Move to Editing"
        case .markPublished: "Mark as Published"
        }
    }

    var systemImage: String {
        switch self {
        case .startScript: "doc.badge.plus"
        case .finish: "pencil.line"
        case .planShots: "list.bullet.rectangle"
        case .startFilming: "video.fill"
        case .moveToEditing: "film.stack"
        case .markPublished: "checkmark.circle"
        }
    }

    /// What the button does, for VoiceOver.
    var hint: String {
        switch self {
        case .startScript: "Creates this video's script and opens it"
        case .finish(let section): "Opens the script at the \(section.title.lowercased())"
        case .planShots: "Opens the room at its shot list"
        case .startFilming: "Opens the camera with this video's script"
        case .moveToEditing: "Moves this video to Editing"
        case .markPublished: "Moves this video to Published"
        }
    }

    /// True when the step needs the video's room (shots and filming live
    /// there). Without one, the hero opens the room screen, which offers
    /// to open one.
    var needsRoom: Bool {
        switch self {
        case .planShots, .startFilming: true
        default: false
        }
    }

    // MARK: The step

    /// The next real step for a video. Nil once it's published.
    static func step(for video: Video, takeCount: Int) -> NextStep? {
        switch video.stage {
        case .published:
            return nil
        case .editing:
            return .markPublished
        case .filming where takeCount > 0:
            return .moveToEditing
        case .idea, .scripted, .filming:
            return preparing(video)
        }
    }

    /// Before filming: script, then a final script, then shots.
    private static func preparing(_ video: Video) -> NextStep {
        guard let script = video.script else { return .startScript }
        switch FilmingBuffer.scriptMissing(script) {
        case .script:
            // A script with nothing written yet: start at the top.
            return .finish(ScriptSection.allCases[0])
        case .sectionsNotFinal(let open):
            return .finish(open.first ?? ScriptSection.allCases[0])
        case .shotList, nil:
            break
        }
        guard let room = video.room, FilmingBuffer.hasShotList(room) else { return .planShots }
        return .startFilming
    }

    // MARK: The video

    /// One video in progress, with whatever it's linked to.
    struct Video: Identifiable, Hashable, Sendable {
        let id: String
        let title: String
        let stage: PipelineStatus
        let dueDate: Date?
        /// The latest change to the card, room or script.
        let updatedAt: Date
        let item: ContentItem?
        let room: VideoRoom?
        let script: Script?
        let idea: Idea?

        /// Where tapping the hero goes. Nil only for a card with neither a
        /// room nor an idea.
        var destination: StandupDestination? {
            if let room { return .room(id: room.id, title: room.title) }
            if let idea { return .idea(idea) }
            return nil
        }
    }

    /// Every unpublished video: each Pipeline card (with its room and
    /// script), each room without a card, and each idea that hasn't become
    /// a card or room yet.
    static func videos(pipeline: [ContentItem], rooms: [VideoRoom], scripts: [Script], ideas: [Idea]) -> [Video] {
        var videos: [Video] = []
        var usedRooms: Set<VideoRoom.ID> = []
        var usedIdeas: Set<Idea.ID> = []

        for item in pipeline {
            let room = ProducerStandup.room(for: item, in: rooms)
            if let room { usedRooms.insert(room.id) }
            if let ideaID = item.ideaId ?? room?.ideaID { usedIdeas.insert(ideaID) }
            guard item.status != .published else { continue }
            let script = room.flatMap { FilmingBuffer.script(for: $0, in: scripts) }
                ?? item.scriptId.flatMap { id in scripts.first { $0.id == id } }
                ?? item.ideaId.flatMap { id in scripts.first { $0.ideaId == id } }
            let idea = (item.ideaId ?? room?.ideaID).flatMap { id in ideas.first { $0.id == id } }
            // The room's title when there is one, like the standup.
            videos.append(Video(
                id: item.id, title: room?.title ?? item.title, stage: item.status, dueDate: item.dueDate,
                updatedAt: latest(item.updatedAt, room?.updatedAt, script?.updatedAt),
                item: item, room: room, script: script, idea: idea
            ))
        }
        for room in rooms where !usedRooms.contains(room.id) {
            if let ideaID = room.ideaID { usedIdeas.insert(ideaID) }
            guard room.stage != .published else { continue }
            let script = FilmingBuffer.script(for: room, in: scripts)
            videos.append(Video(
                id: room.id, title: room.title, stage: room.stage, dueDate: nil,
                updatedAt: latest(room.updatedAt, script?.updatedAt),
                item: nil, room: room, script: script,
                idea: room.ideaID.flatMap { id in ideas.first { $0.id == id } }
            ))
        }
        for idea in ideas where !usedIdeas.contains(idea.id) {
            let script = scripts.first { $0.ideaId == idea.id }
            videos.append(Video(
                id: idea.id, title: idea.title, stage: .idea, dueDate: nil,
                updatedAt: latest(idea.updatedAt, script?.updatedAt),
                item: nil, room: nil, script: script, idea: idea
            ))
        }
        return videos
    }

    /// The overdue or soonest dated video; with none dated, the one changed
    /// most recently. Nil when nothing is in progress.
    static func pick(_ videos: [Video]) -> Video? {
        let open = videos.filter { $0.stage != .published }
        let dated = open.filter { $0.dueDate != nil }
        if !dated.isEmpty {
            return dated.min { a, b in
                guard let aDue = a.dueDate, let bDue = b.dueDate, aDue != bDue else {
                    return a.updatedAt > b.updatedAt
                }
                return aDue < bDue
            }
        }
        return open.max { $0.updatedAt < $1.updatedAt }
    }

    private static func latest(_ dates: Date?...) -> Date {
        dates.compactMap { $0 }.max() ?? .distantPast
    }
}
