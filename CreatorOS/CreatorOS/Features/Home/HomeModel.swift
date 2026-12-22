//
//  HomeModel.swift
//  CreatorOS
//
//  Everything the Home tab shows: the health score, the channel snapshot,
//  the next pipeline item that's due, the filming buffer (rooms and
//  scripts, counted by FilmingBuffer), and the Producer's week-after
//  questions (ProducerRetro).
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
    private(set) var phase: Phase = .loading
    /// The channel's numbers are on their way (after the rest of Home).
    private(set) var isLoadingChannel = false
    /// A refresh that failed while content was already showing. Shown
    /// inline above it, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?

    private let api: any CreatorAPI
    private var hasLoaded = false

    init(api: any CreatorAPI) {
        self.api = api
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
            self.pipeline = try await pipeline
            self.rooms = await rooms ?? self.rooms
            self.scripts = await scripts ?? self.scripts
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
        let loadedDashboard = await dashboard
        self.dashboard = loadedDashboard ?? self.dashboard
        self.health = await health ?? self.health
        // A refresh that can't reach the dashboard keeps what was known.
        if loadedDashboard != nil || self.dashboard == nil {
            channel = ChannelConnection(dashboard: loadedDashboard)
        }
        youtubeVideos = await videos ?? youtubeVideos
        // After the channel, so a video's YouTube publish date is known.
        refreshRetro()
        WidgetSync.update(pipeline: pipeline, health: self.health, isSampleData: isDeviceOnly(api))
    }

    /// The Producer's next video, the same one the widget shows: the
    /// unpublished item due soonest, overdue first.
    var nextUp: ContentItem? {
        ProducerSchedule.nextVideo(in: pipeline)
    }

    /// With nothing scheduled: the unpublished video changed most recently
    /// that has no date yet, for Next Up to offer a date.
    var undated: ContentItem? {
        pipeline
            .filter { $0.status != .published && $0.dueDate == nil }
            .max { ($0.updatedAt ?? .distantPast) < ($1.updatedAt ?? .distantPast) }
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
