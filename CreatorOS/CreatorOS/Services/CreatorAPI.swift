//
//  CreatorAPI.swift
//  CreatorOS
//
//  The one seam between native screens and CreatorOS data. Screens read the
//  client from the environment (`@Environment(\.creatorAPI)`) and never know
//  which implementation they're talking to.
//
//  AuthSession picks the implementation: `LiveCreatorAPI` (/api/v1, bearer
//  token) when a token is in the Keychain, otherwise `MockCreatorAPI`
//  (in-memory SampleData).
//

import SwiftUI

// MARK: - Protocol

protocol CreatorAPI: Sendable {

    // Idea Lab
    func listIdeas() async throws -> [Idea]
    func createIdea(_ idea: NewIdea) async throws -> Idea
    /// Saves title, notes and series fields. Returns the stored idea.
    func updateIdea(_ idea: Idea) async throws -> Idea
    func deleteIdea(id: Idea.ID) async throws
    /// The series an idea can belong to (for the series picker).
    func listSeries() async throws -> [Series]

    // Script Studio
    func listScripts() async throws -> [Script]
    func getScript(id: Script.ID) async throws -> Script
    /// Saves every section and its completion state. Returns the stored script.
    func updateScript(_ script: Script) async throws -> Script

    // Pipeline
    func listPipeline() async throws -> [ContentItem]
    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem

    // Home and Coach
    func dashboardSnapshot() async throws -> DashboardSnapshot
    func coachInsights() async throws -> [CoachInsight]
    func healthScore() async throws -> HealthScore
}

nonisolated enum CreatorAPIError: LocalizedError, Equatable {
    case notFound
    case invalid(String)
    /// No token, or the server rejected it (401). AuthSession signs out.
    case signedOut
    case offline
    case server(status: Int)
    /// The server answered with something the app couldn't read.
    case unexpectedResponse

    var errorDescription: String? {
        switch self {
        case .notFound: "That item no longer exists. It may have been deleted on another device."
        case .invalid(let reason): reason
        case .signedOut: "You've been signed out of CreatorOS. Sign in again to see your account."
        case .offline: "You're offline. Check your connection and try again."
        case .server: "CreatorOS is having trouble right now. Try again in a moment."
        case .unexpectedResponse: "Something went wrong talking to CreatorOS. Try again."
        }
    }
}

// MARK: - Environment

extension EnvironmentValues {
    /// The data client for native screens. CreatorOSApp sets it once at the
    /// root; previews get the shared mock by default.
    @Entry var creatorAPI: any CreatorAPI = MockCreatorAPI.shared
}

// MARK: - Mock

/// In-memory stand-in for the backend, seeded from SampleData. Each call
/// waits a short, realistic moment so loading states get exercised. Changes
/// last until the app quits.
actor MockCreatorAPI: CreatorAPI {

    /// One shared instance, so the environment's default value is stable
    /// (a new mock per read would throw away every change).
    static let shared = MockCreatorAPI()

    private let latency: Duration
    private var ideas: [Idea]
    private var scripts: [Script]
    private var pipeline: [ContentItem]

    /// Pass `.zero` latency for previews and tests, and `ideas: []` to see
    /// empty states.
    init(latency: Duration = .milliseconds(350), ideas: [Idea] = SampleData.ideas) {
        self.latency = latency
        self.ideas = ideas
        scripts = SampleData.scripts
        pipeline = SampleData.pipeline
    }

    // MARK: Idea Lab

    func listIdeas() async throws -> [Idea] {
        try await simulateNetwork()
        return ideas.sorted { $0.updatedAt > $1.updatedAt }
    }

    func createIdea(_ newIdea: NewIdea) async throws -> Idea {
        try await simulateNetwork()
        let title = try Self.validatedTitle(newIdea.title)
        let now = Date.now
        let idea = Idea(
            id: UUID().uuidString,
            title: title,
            notes: newIdea.notes,
            seriesId: newIdea.seriesId,
            episodeNumber: newIdea.episodeNumber,
            createdAt: now,
            updatedAt: now
        )
        ideas.append(idea)
        return idea
    }

    func updateIdea(_ idea: Idea) async throws -> Idea {
        try await simulateNetwork()
        guard let index = ideas.firstIndex(where: { $0.id == idea.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = idea
        stored.title = try Self.validatedTitle(idea.title)
        stored.updatedAt = .now
        ideas[index] = stored
        return stored
    }

    func deleteIdea(id: Idea.ID) async throws {
        try await simulateNetwork()
        guard let index = ideas.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        ideas.remove(at: index)
    }

    func listSeries() async throws -> [Series] {
        try await simulateNetwork()
        return SampleData.series
    }

    // MARK: Script Studio

    func listScripts() async throws -> [Script] {
        try await simulateNetwork()
        return scripts.sorted { $0.updatedAt > $1.updatedAt }
    }

    func getScript(id: Script.ID) async throws -> Script {
        try await simulateNetwork()
        guard let script = scripts.first(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        return script
    }

    func updateScript(_ script: Script) async throws -> Script {
        try await simulateNetwork()
        guard let index = scripts.firstIndex(where: { $0.id == script.id }) else {
            throw CreatorAPIError.notFound
        }
        var stored = script
        stored.title = try Self.validatedTitle(script.title)
        stored.updatedAt = .now
        scripts[index] = stored
        return stored
    }

    // MARK: Pipeline

    func listPipeline() async throws -> [ContentItem] {
        try await simulateNetwork()
        return pipeline
    }

    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        try await simulateNetwork()
        guard let index = pipeline.firstIndex(where: { $0.id == id }) else {
            throw CreatorAPIError.notFound
        }
        pipeline[index].status = status
        return pipeline[index]
    }

    // MARK: Home and Coach

    func dashboardSnapshot() async throws -> DashboardSnapshot {
        try await simulateNetwork()
        return SampleData.dashboard
    }

    func coachInsights() async throws -> [CoachInsight] {
        try await simulateNetwork()
        return SampleData.insights
    }

    func healthScore() async throws -> HealthScore {
        try await simulateNetwork()
        return SampleData.healthScore
    }

    // MARK: Helpers

    /// Throws CancellationError if the calling task is cancelled (for
    /// example the screen went away), like a real request would.
    private func simulateNetwork() async throws {
        if latency > .zero {
            try await Task.sleep(for: latency)
        }
        try Task.checkCancellation()
    }

    /// Mirrors the web app's rule: a title can't be blank.
    private nonisolated static func validatedTitle(_ title: String) throws -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw CreatorAPIError.invalid("Give it a title first.")
        }
        return trimmed
    }
}
