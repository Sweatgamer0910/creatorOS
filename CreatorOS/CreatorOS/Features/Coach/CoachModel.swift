//
//  CoachModel.swift
//  CreatorOS
//
//  The Analyst's screen (the Coach tab): published videos with YouTube's
//  own counts, and the rule-based channel insights, each one labeled.
//  Without a YouTube channel there's nothing to read, and the screen says
//  how to connect instead of failing.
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
    /// Newest first.
    private(set) var videos: [PublishedVideo] = []
    /// Why videos couldn't load, while insights still did.
    private(set) var videosMessage: String?
    private(set) var phase: Phase = .loading
    private(set) var channel: ChannelConnection = .unknown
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

    func load() async {
        let dashboard = try? await api.dashboardSnapshot()
        if dashboard != nil || !hasLoaded {
            channel = ChannelConnection(dashboard: dashboard)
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
}
