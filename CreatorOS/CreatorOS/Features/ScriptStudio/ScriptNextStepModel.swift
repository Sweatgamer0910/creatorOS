//
//  ScriptNextStepModel.swift
//  CreatorOS
//
//  The end of a finished script: which video it belongs to, and the one
//  step that moves that video forward (NextStep, the same rule as Home's
//  hero). Loads the Pipeline, rooms and ideas quietly; if they can't load,
//  the page simply ends without a step.
//

import Foundation

@Observable
@MainActor
final class ScriptNextStepModel {

    enum Outcome: Hashable {
        /// The room, opened at a part of it.
        case room(StandupDestination, RoomFocus?)
        /// The camera, for this room.
        case filming(VideoRoom.ID, Script?)
        /// The stage moved.
        case moved
    }

    private(set) var pipeline: [ContentItem] = []
    private(set) var rooms: [VideoRoom] = []
    private(set) var ideas: [Idea] = []
    private(set) var isTakingStep = false
    var errorMessage: String?

    private let api: any CreatorAPI

    init(api: any CreatorAPI) {
        self.api = api
    }

    func load() async {
        async let pipeline = try? api.listPipeline()
        async let rooms = try? api.listRooms()
        async let ideas = try? api.listIdeas()
        self.pipeline = await pipeline ?? self.pipeline
        self.rooms = await rooms ?? self.rooms
        self.ideas = await ideas ?? self.ideas
    }

    func video(for script: Script) -> NextStep.Video? {
        ScriptPage.video(for: script, pipeline: pipeline, rooms: rooms, ideas: ideas)
    }

    /// Takes the step the way Home's hero does.
    func take(_ step: NextStep, on video: NextStep.Video) async -> Outcome? {
        guard !isTakingStep else { return nil }
        isTakingStep = true
        defer { isTakingStep = false }
        do {
            switch step {
            case .startScript, .finish:
                return nil
            case .planShots:
                return video.destination.map { .room($0, .shots) }
            case .startFilming:
                // Takes belong to a room; without one, the room screen
                // offers to open it.
                guard let room = video.room else { return video.destination.map { .room($0, .shots) } }
                return .filming(room.id, video.script)
            case .moveToEditing, .markPublished:
                let stage: PipelineStatus = step == .moveToEditing ? .editing : .published
                if let room = video.room {
                    _ = try await TeamDesk.shared.moveStage(of: room, to: stage, api: api)
                } else if let item = video.item {
                    _ = try await api.moveContentItem(id: item.id, to: stage)
                    await Reminders.shared.reschedule(using: api)
                } else {
                    return nil
                }
                // A stage change is `.selection` (DESIGN.md rule 8).
                Haptics.selection()
                await load()
                return .moved
            }
        } catch is CancellationError {
            return nil
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return nil
        }
    }
}
