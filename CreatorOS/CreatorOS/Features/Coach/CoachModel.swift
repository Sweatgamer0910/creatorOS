//
//  CoachModel.swift
//  CreatorOS
//
//  The Growth tab: the channel's captures (for the lead sentence and
//  chart), the rule-based insights sorted into advice and observations
//  (GrowthAdvice), the creator's progress on that advice
//  (InsightProgressLog), and the published videos. Without a YouTube
//  channel there's nothing to read, and the screen says how to connect
//  instead of failing.
//

import Foundation

@Observable
@MainActor
final class CoachModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var insights: [CoachInsight] = []
    private(set) var videos: [PublishedVideo] = []
    /// Why videos couldn't load, while insights still did.
    private(set) var videosMessage: String?
    private(set) var dashboard: DashboardSnapshot?
    private(set) var phase: Phase = .loading
    private(set) var channel: ChannelConnection = .unknown
    /// A refresh that failed while content was already showing. Shown
    /// inline above it, with Retry; cleared by the next successful load.
    private(set) var refreshError: String?
    /// A step, idea or lesson that couldn't save, shown once.
    var errorMessage: String?
    var videoOrder: GrowthAdvice.VideoOrder = .newest

    let progress: InsightProgressLog
    private let api: any CreatorAPI
    private var hasLoaded = false

    init(api: any CreatorAPI, progress: InsightProgressLog) {
        self.api = api
        self.progress = progress
    }

    // MARK: Sections

    var tryNext: [CoachInsight] { GrowthAdvice.tryNext(insights, marked: progress.marked) }
    var numbersSay: [CoachInsight] { GrowthAdvice.numbersSay(insights) }
    var sortedVideos: [PublishedVideo] { GrowthAdvice.sorted(videos, by: videoOrder) }
    var headline: String? { dashboard.flatMap { GrowthAdvice.headline(history: $0.history) } }

    /// The insight's next step, when it can do something right now:
    /// comparing needs a published video to compare.
    func step(for insight: CoachInsight) -> GrowthStep? {
        guard let step = GrowthStep.step(for: insight.id) else { return nil }
        if step == .compareRecentVideos, videos.isEmpty { return nil }
        return step
    }

    /// The newest published video, for "Compare Recent Videos".
    var newestVideo: PublishedVideo? { GrowthAdvice.sorted(videos, by: .newest).first }

    // MARK: Loading

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        let loadedDashboard = try? await api.dashboardSnapshot()
        if loadedDashboard != nil || !hasLoaded {
            channel = ChannelConnection(dashboard: loadedDashboard)
            dashboard = loadedDashboard
        }
        if channel == .notConnected {
            insights = []
            videos = []
            videosMessage = nil
            phase = .loaded
            hasLoaded = true
            refreshError = nil
            return
        }
        do {
            async let loadedInsights = api.coachInsights()
            async let loadedVideos = api.listPublishedVideos()
            insights = try await loadedInsights
            do {
                videos = try await loadedVideos
                videosMessage = nil
            } catch {
                videos = []
                videosMessage = ChannelMemoryModel.message(for: error)
            }
            phase = .loaded
            hasLoaded = true
            refreshError = nil
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
            if hasLoaded {
                refreshError = message
            } else {
                phase = .failed(message)
            }
        }
    }

    // MARK: Progress

    /// Tapping the current status again clears it (back to Try next).
    /// Done is "something done" in DESIGN.md's table, so it confirms.
    func mark(_ insight: CoachInsight, as status: InsightProgressLog.Status) {
        if progress.status(of: insight.id) == status {
            progress.clear(insight.id)
        } else {
            progress.mark(insight, as: status)
            if status == .done { Haptics.success() }
        }
    }

    /// "What happened?", saved word for word to Channel Memory as the
    /// creator's own lesson.
    func saveLesson(_ answer: String, about insight: CoachInsight) async -> Bool {
        guard let entry = GrowthAdvice.lesson(answer: answer, about: insight) else { return false }
        do {
            _ = try await api.createMemoryEntry(entry)
            Haptics.success()
            return true
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return false
        }
    }

    // MARK: Next steps

    /// The card to date for "Set a Due Date": the next video by Home's
    /// rule (NextStep), among those with a Pipeline card. Nil with none.
    func nextCardToDate() async -> ContentItem? {
        do {
            async let pipeline = api.listPipeline()
            async let rooms = try? api.listRooms()
            async let scripts = try? api.listScripts()
            let videos = NextStep.videos(
                pipeline: try await pipeline, rooms: await rooms ?? [], scripts: await scripts ?? [], ideas: []
            )
            return NextStep.pick(videos.filter { $0.item != nil })?.item
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            return nil
        }
    }

    /// "Start an Idea": saves it to Idea Lab.
    func saveIdea(_ title: String) async -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        do {
            _ = try await api.createIdea(NewIdea(title: trimmed))
            Haptics.success()
            return true
        } catch {
            errorMessage = ChannelMemoryModel.message(for: error)
            Haptics.error()
            return false
        }
    }
}
