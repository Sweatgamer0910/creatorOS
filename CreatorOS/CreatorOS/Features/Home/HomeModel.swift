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
    /// A refresh that failed while content was already showing.
    var errorMessage: String?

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
            WidgetSync.update(pipeline: self.pipeline, health: self.health, isSampleData: api is MockCreatorAPI)
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
            if hasLoaded {
                errorMessage = message
            } else {
                phase = .failed(message)
            }
        }
    }

    /// The unpublished item with the earliest due date. Overdue items come
    /// first, since they need attention most.
    var nextUp: ContentItem? {
        pipeline
            .filter { $0.status != .published && $0.dueDate != nil }
            .min { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }
}
