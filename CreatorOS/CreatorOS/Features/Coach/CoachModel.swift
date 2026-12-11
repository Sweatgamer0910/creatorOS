//
//  CoachModel.swift
//  CreatorOS
//
//  The Growth Coach feed: rule-based insights, each one labeled.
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
    private(set) var phase: Phase = .loading
    /// A refresh that failed while insights were already showing.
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
            insights = try await api.coachInsights()
            phase = .loaded
            hasLoaded = true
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
}
