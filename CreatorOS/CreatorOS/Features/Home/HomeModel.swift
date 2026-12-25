//
//  HomeModel.swift
//  CreatorOS
//
//  Everything the Home tab shows: the next video and its one step
//  (NextStep), the filming buffer (rooms and scripts, counted by
//  FilmingBuffer), the Producer's week-after questions (ProducerRetro),
//  the channel snapshot and health score, and Growth's top insight.
//
//  Only the Pipeline is required. Without a YouTube channel (or when the
//  channel numbers can't load) everything else on Home still shows, and
//  the channel cards say how to connect.
//

import Foundation

@Observable
@MainActor
final class HomeModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var health: HealthScore?
    private(set) var dashboard: DashboardSnapshot?
    private(set) var channel: ChannelConnection = .unknown
    /// The video the Producer asks about this week, if any.
    private(set) var retro: ProducerRetro.Video?
    private var youtubeVideos: [PublishedVideo] = []
    private(set) var pipeline: [ContentItem] = []
    private(set) var rooms: [VideoRoom] = []
    private(set) var scripts: [Script] = []
    private(set) var ideas: [Idea] = []
    /// Channel Memory, for the interview row. Nil until read, or when it
    /// can't be (then the row stays away rather than guess).
    private(set) var memory: [ChannelMemoryEntry]?
    /// The first run's idea, which leads Home for its first week.
    private(set) var heroPin: FirstRun.HeroPin?
    /// Growth's insights; Home shows GrowthAdvice.top, Growth's first.
    private(set) var insights: [CoachInsight] = []
    private(set) var phase: Phase = .loading
    /// The channel's numbers are on their way (after the rest of Home).
    private(set) var isLoadingChannel = false
    /// A refresh that failed while content was already showing. Shown
    /// inline above it, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?

    private let api: any CreatorAPI
    private let pins: FirstRun.PinStore
    private var hasLoaded = false

    init(api: any CreatorAPI, pins: FirstRun.PinStore = FirstRun.PinStore()) {
        self.api = api
        self.pins = pins
    }

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    /// Two stages, so Home is the app's first content at launch without
    /// waiting on the network: the creator's own work comes from the local
    /// store and shows at once; the channel's numbers (never cached) follow.
    func load() async {
        do {
            async let pipeline = api.listPipeline()
            // Rooms and scripts add to Home; if they can't load, the rest
            // still shows.
            async let rooms = try? api.listRooms()
            async let scripts = try? api.listScripts()
            async let ideas = try? api.listIdeas()
            async let memory = try? api.listMemory()
            self.pipeline = try await pipeline
            self.rooms = await rooms ?? self.rooms
            self.scripts = await scripts ?? self.scripts
            self.ideas = await ideas ?? self.ideas
            self.memory = await memory ?? self.memory
            refreshHeroPin()
            if !hasLoaded { PerformanceMarks.firstContent() }
            phase = .loaded
            hasLoaded = true
            refreshError = nil
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
            return
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
            if hasLoaded {
                refreshError = message
            } else {
                phase = .failed(message)
            }
            return
        }
        await loadChannel()
    }

    /// The channel's numbers, from the server (or samples when signed
    /// out). Whatever can't load (no channel, offline), the rest of Home
    /// still shows.
    private func loadChannel() async {
        isLoadingChannel = true
        defer { isLoadingChannel = false }
        async let health = try? api.healthScore()
        async let dashboard = try? api.dashboardSnapshot()
        async let videos = try? api.listPublishedVideos()
        async let insights = try? api.coachInsights()
        let loadedDashboard = await dashboard
        self.dashboard = loadedDashboard ?? self.dashboard
        self.health = await health ?? self.health
        // A refresh that can't reach the dashboard keeps what was known.
        if loadedDashboard != nil || self.dashboard == nil {
            channel = ChannelConnection(dashboard: loadedDashboard)
        }
        youtubeVideos = await videos ?? youtubeVideos
        self.insights = await insights ?? self.insights
        // After the channel, so a video's YouTube publish date is known.
        refreshRetro()
        WidgetSync.update(
            pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: ideas,
            source: isDeviceOnly(api) ? .device : .account
        )
    }

    // MARK: The next video

    /// Every video in progress: cards, rooms without cards, loose ideas.
    var videos: [NextStep.Video] {
        NextStep.videos(pipeline: pipeline, rooms: rooms, scripts: scripts, ideas: ideas)
    }

    /// Home's hero: overdue or soonest dated, else changed most recently.
    /// Nil with nothing in progress, when the hero becomes quick capture.
    /// The first run's idea leads for its first week (FirstRun.hero).
    var hero: NextStep.Video? {
        FirstRun.hero(in: videos, pin: heroPin)
    }

    /// Reads the pin, moving it to the server's id once the idea has
    /// synced (an idea typed before signing in gets a new id on upload).
    private func refreshHeroPin() {
        guard var pin = pins.pin else {
            heroPin = nil
            return
        }
        let resolved = resolvedID(pin.ideaID, in: api)
        if resolved != pin.ideaID {
            pin.ideaID = resolved
            pins.pin = pin
        }
        heroPin = pin
    }

    /// Whether Home offers the Channel Memory interview: nothing of the
    /// creator's own in memory yet, and not declined.
    func offersInterview(isDeclined: Bool) -> Bool {
        guard let memory else { return false }
        return InterviewOffer.shouldOffer(memory: memory, isDeclined: isDeclined)
    }

    // MARK: Taking the step

    /// Where the hero's button leads once its step is done.
    enum StepOutcome: Hashable {
        /// The script editor, with the cursor in this section.
        case script(Script, ScriptSection)
        /// The room, opened at a part of it.
        case room(StandupDestination, RoomFocus?)
        /// The camera, for this room.
        case filming(VideoRoom.ID, Script?)
        /// The stage moved; Home already shows the next step.
        case moved
    }

    /// The button is working (starting a script, moving a stage).
    private(set) var isTakingStep = false
    /// Why the last step or quick capture failed, shown once.
    var stepError: String?

    /// Takes the hero's step. Saves happen here, with the haptic after the
    /// real result; opening a screen is left to the view.
    func take(_ step: NextStep, on video: NextStep.Video) async -> StepOutcome? {
        guard !isTakingStep else { return nil }
        isTakingStep = true
        defer { isTakingStep = false }
        let desk = TeamDesk.shared
        do {
            switch step {
            case .startScript:
                let script: Script
                if let room = video.room {
                    script = try await desk.startScript(in: room, api: api)
                } else if let idea = video.idea {
                    script = try await desk.startScript(for: idea, api: api)
                } else if let item = video.item {
                    script = try await desk.startScript(forCard: item, api: api)
                } else {
                    return nil
                }
                Haptics.success()
                await load()
                return .script(script, ScriptSection.allCases[0])
            case .finish(let section):
                guard let script = video.script else { return nil }
                return .script(script, section)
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
                    _ = try await desk.moveStage(of: room, to: stage, api: api)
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
            stepError = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return nil
        }
    }

    /// Quick capture, when nothing is in progress: saves the idea to Idea
    /// Lab, and it becomes the hero.
    func saveIdea(_ title: String) async -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isTakingStep else { return false }
        isTakingStep = true
        defer { isTakingStep = false }
        do {
            _ = try await api.createIdea(NewIdea(title: trimmed))
            Haptics.success()
            await load()
            return true
        } catch {
            stepError = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return false
        }
    }

    // MARK: The Producer's week-after questions

    /// Picks the video to ask about, recording publish dates as it goes.
    func refreshRetro(now: Date = .now) {
        let log = PublishLog.shared
        let videos = ProducerRetro.publishedVideos(
            items: pipeline, rooms: rooms, youtube: channel == .connected ? youtubeVideos : [], log: log, now: now
        )
        retro = ProducerRetro.due(in: videos, answered: log.answered, now: now)
    }

    /// Saves the creator's answers to Channel Memory as their own notes,
    /// one at a time. `onSaved` reports each one that's in, so if a later
    /// one fails the sheet keeps only what still needs saving (a retry
    /// never saves an answer twice).
    func saveRetro(
        _ video: ProducerRetro.Video,
        answers: [ProducerRetro.Question: String],
        onSaved: (ProducerRetro.Question) -> Void
    ) async throws {
        for question in ProducerRetro.Question.allCases {
            guard let entry = ProducerRetro.entries(for: [question: answers[question] ?? ""], title: video.title).first else {
                continue
            }
            _ = try await api.createMemoryEntry(entry)
            onSaved(question)
        }
        PublishLog.shared.markAnswered(video.id)
        refreshRetro()
    }

    /// "Not this one": the Producer won't ask about it again.
    func skipRetro(_ video: ProducerRetro.Video) {
        PublishLog.shared.markAnswered(video.id)
        refreshRetro()
    }

    func buffer(target: Int) -> FilmingBuffer.Status {
        FilmingBuffer.status(rooms: rooms, scripts: scripts, target: target)
    }
}
