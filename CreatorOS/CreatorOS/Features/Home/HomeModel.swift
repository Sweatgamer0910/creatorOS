//
//  HomeModel.swift
//  CreatorOS
//
//  Everything the Home tab shows: the health score, the channel snapshot
//  and the next pipeline item that's due.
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
    private(set) var pipeline: [ContentItem] = []
    private(set) var phase: Phase = .loading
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
        do {
            async let health = api.healthScore()
            async let dashboard = api.dashboardSnapshot()
            async let pipeline = api.listPipeline()
            (self.health, self.dashboard, self.pipeline) = try await (health, dashboard, pipeline)
            phase = .loaded
            hasLoaded = true
            refreshError = nil
            WidgetSync.update(pipeline: self.pipeline, health: self.health, isSampleData: isDeviceOnly(api))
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

    /// The Producer's next video, the same one the widget shows: the
    /// unpublished item due soonest, overdue first.
    var nextUp: ContentItem? {
        ProducerSchedule.nextVideo(in: pipeline)
    }
}
