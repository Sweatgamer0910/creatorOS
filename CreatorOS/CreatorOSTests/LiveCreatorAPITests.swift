//
//  LiveCreatorAPITests.swift
//  CreatorOSTests
//
//  Every endpoint LiveCreatorAPI calls, decoded from the JSON the real
//  /api/v1 sends (ContractFixtures), through StubURLProtocol: no network.
//  Also what the app sends, and how each failure maps to an error.
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("API decoding")
struct LiveCreatorAPIDecodingTests {

    private static let contractDate = Date(timeIntervalSince1970: 1_796_981_400) // 2026-12-11T09:30:00Z

    @Test func ideasDecodeFromABareArrayIgnoringExtraKeys() async throws {
        let server = StubServer(["GET /api/v1/ideas": .json(200, ContractFixtures.ideas)])
        let ideas = try await server.api().listIdeas()

        #expect(ideas.map(\.id) == ["i1", "i2"])
        #expect(ideas[0].notes == nil)
        #expect(ideas[0].seriesId == nil)
        #expect(ideas[1].seriesId == "se1")
        #expect(ideas[1].episodeNumber == 2)
        #expect(ideas[0].createdAt == Self.contractDate)
    }

    @Test func seriesDecodeWithOrWithoutOptionalFields() async throws {
        let server = StubServer(["GET /api/v1/series": .json(200, ContractFixtures.series)])
        let series = try await server.api().listSeries()

        #expect(series.map(\.id) == ["se1", "se2"])
        #expect(series[0].description == nil)
        #expect(series[1].cadence == "weekly")
    }

    @Test func scriptsDecodeFromListAndSingleRoutes() async throws {
        let server = StubServer([
            "GET /api/v1/scripts": .json(200, ContractFixtures.scripts),
            "GET /api/v1/scripts/s1": .json(200, ContractFixtures.script),
        ])
        let api = server.api()

        let scripts = try await api.listScripts()
        #expect(scripts.count == 1)
        #expect(scripts[0].hookComplete == false)
        #expect(scripts[0].updatedAt == Self.contractDate)

        let script = try await api.getScript(id: "s1")
        #expect(script.id == "s1")
        #expect(script.hook.isEmpty)
        #expect(script.ideaId == nil)
    }

    @Test func pipelineDecodesStatusesDueDatesAndLinks() async throws {
        let server = StubServer(["GET /api/v1/pipeline": .json(200, ContractFixtures.pipeline)])
        let items = try await server.api().listPipeline()

        #expect(items.count == 2)
        #expect(items[0].status == .filming)
        #expect(items[0].dueDate == nil)
        #expect(items[1].status == .editing)
        #expect(items[1].dueDate == Self.contractDate)
        #expect(items[1].ideaId == "i2")
        #expect(items[1].scriptId == "s1")
    }

    @Test func dashboardDecodesEveryShapeTheServerSends() async throws {
        let full = StubServer(["GET /api/v1/dashboard": .json(200, ContractFixtures.dashboard)])
        let dashboard = try await full.api().dashboardSnapshot()
        #expect(dashboard.channelTitle == "My Channel")
        #expect(dashboard.history.map(\.subscriberCount) == [9, 10])
        #expect(dashboard.latest?.viewCount == 200)
        #expect(dashboard.latest?.watchTimeMinutes == nil)

        let single = StubServer(["GET /api/v1/dashboard": .json(200, ContractFixtures.dashboardSinglePoint)])
        let today = try await single.api().dashboardSnapshot()
        #expect(today.history.count == 1)
        // One capture is a number, not a trend: nothing to plot.
        #expect(!Sparkline.isPlottable(today.history.map { Double($0.viewCount) }))

        let none = StubServer(["GET /api/v1/dashboard": .json(200, ContractFixtures.dashboardNoChannel)])
        let empty = try await none.api().dashboardSnapshot()
        #expect(empty.channelTitle == nil)
        #expect(empty.history.isEmpty)
        #expect(empty.latest == nil)
    }

    @Test func healthScoreAlwaysDecodesWithItsLabel() async throws {
        let server = StubServer(["GET /api/v1/health-score": .json(200, ContractFixtures.healthScore)])
        let score = try await server.api().healthScore()
        #expect(score.score == 70)
        #expect(score.label == .good)
        #expect(score.type == .pattern)
        #expect(score.confidence == .medium)

        let noChannel = StubServer(["GET /api/v1/health-score": .json(200, ContractFixtures.healthScoreNoChannel)])
        let insufficient = try await noChannel.api().healthScore()
        #expect(insufficient.label == .insufficientData)
        #expect(insufficient.type == .fact)
        #expect(insufficient.confidence == .high)
    }

    @Test func coachInsightsDecodeWithTheirLabels() async throws {
        let server = StubServer(["GET /api/v1/coach/insights": .json(200, ContractFixtures.coachInsights)])
        let insights = try await server.api().coachInsights()

        #expect(insights.map(\.type) == [.fact, .pattern])
        #expect(insights.map(\.confidence) == [.high, .medium])
        #expect(insights[0].evidence == nil)
        #expect(insights[0].trendData == nil)
        #expect(insights[1].trendData == [4, 6, 5.5, 9])
    }

    @Test func publishedVideosDecodeWithNullableCounts() async throws {
        let server = StubServer(["GET /api/v1/videos/published": .json(200, ContractFixtures.publishedVideos)])
        let videos = try await server.api().listPublishedVideos()

        #expect(videos.count == 1)
        #expect(videos[0].id == "dQw4w9WgXcQ")
        #expect(videos[0].contentItemID == nil)
        #expect(videos[0].latest?.viewCount == 120)
        #expect(videos[0].latest?.likeCount == 9)
        #expect(videos[0].latest?.commentCount == nil)
    }

    @Test func datesDecodeWithAndWithoutMilliseconds() async throws {
        let withoutMilliseconds = ContractFixtures.item.replacingOccurrences(
            of: #""dueDate":null"#, with: #""dueDate":"2026-12-11T09:30:00Z""#
        )
        let server = StubServer(["GET /api/v1/pipeline": .json(200, "[\(withoutMilliseconds)]")])
        let items = try await server.api().listPipeline()
        #expect(items[0].dueDate == Self.contractDate)
    }

    @Test func emptyListsDecode() async throws {
        let server = StubServer([
            "GET /api/v1/ideas": .json(200, "[]"),
            "GET /api/v1/coach/insights": .json(200, "[]"),
            "GET /api/v1/videos/published": .json(200, "[]"),
        ])
        let api = server.api()
        #expect(try await api.listIdeas().isEmpty)
        #expect(try await api.coachInsights().isEmpty)
        #expect(try await api.listPublishedVideos().isEmpty)
    }
}

@Suite("API writes")
struct LiveCreatorAPIWriteTests {

    @Test func everyRequestCarriesTheBearerToken() async throws {
        let server = StubServer(["GET /api/v1/ideas": .json(200, "[]")])
        _ = try await server.api(token: "abc123").listIdeas()
        #expect(server.requests.first?.authorization == "Bearer abc123")
    }

    @Test func createIdeaPostsJSONAndDecodesThe201() async throws {
        let server = StubServer(["POST /api/v1/ideas": .json(201, ContractFixtures.idea)])
        let idea = try await server.api().createIdea(NewIdea(title: "Idea"))

        #expect(idea.id == "i1")
        let request = try #require(server.requests.first)
        #expect(request.contentType == "application/json")
        #expect(request.bodyObject?["title"] as? String == "Idea")
    }

    @Test func updateIdeaSendsTheWholeIdea() async throws {
        let server = StubServer(["PATCH /api/v1/ideas/i1": .json(200, ContractFixtures.idea)])
        let idea = Idea(id: "i1", title: "Idea", notes: nil, createdAt: .now, updatedAt: .now)
        _ = try await server.api().updateIdea(idea)

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["title"] as? String == "Idea")
        // Swift leaves nil out; the server reads a missing series as "none".
        #expect(body["seriesId"] == nil)
    }

    @Test func deleteIdeaAcceptsAn204WithNoBody() async throws {
        let server = StubServer(["DELETE /api/v1/ideas/i1": .json(204, "")])
        try await server.api().deleteIdea(id: "i1")
        #expect(server.requests.first?.method == "DELETE")
    }

    @Test func updateScriptDecodesTheSavedScript() async throws {
        let server = StubServer([
            "GET /api/v1/scripts/s1": .json(200, ContractFixtures.script),
            "PATCH /api/v1/scripts/s1": .json(200, ContractFixtures.script),
        ])
        let api = server.api()
        var script = try await api.getScript(id: "s1")
        script.hook = "New hook"
        let saved = try await api.updateScript(script)

        #expect(saved.id == "s1")
        let patch = try #require(server.requests.last?.bodyObject)
        #expect(patch["hook"] as? String == "New hook")
    }

    /// The server's schema for this route is `.strict()`: any key besides
    /// `status` and `link` is rejected with a 400.
    @Test func movingACardSendsOnlyItsStatus() async throws {
        let moved = ContractFixtures.item.replacingOccurrences(of: "filming", with: "editing")
        let server = StubServer(["PATCH /api/v1/pipeline/c1": .json(200, moved)])
        let item = try await server.api().moveContentItem(id: "c1", to: .editing)

        #expect(item.status == .editing)
        let body = try #require(server.requests.first?.bodyObject)
        #expect(body.keys.sorted() == ["status"])
        #expect(body["status"] as? String == "editing")
    }

    @Test func idsAreOneEncodedPathSegment() async throws {
        let server = StubServer([:])
        _ = try? await server.api().getScript(id: "../ideas")
        // "/" is encoded, so an id can never reach a different route.
        #expect(server.requests.first?.encodedPath == "/api/v1/scripts/..%2Fideas")
    }
}

@Suite("API errors")
struct LiveCreatorAPIErrorTests {

    /// Records the token the API reported as rejected.
    actor Rejections {
        private(set) var tokens: [String] = []
        func add(_ token: String) { tokens.append(token) }
    }

    @Test func a401ReportsTheRejectedTokenAndSignsOut() async throws {
        let server = StubServer(["GET /api/v1/ideas": .json(401, #"{"error":"Not authenticated"}"#)])
        let rejections = Rejections()
        let api = server.api(token: "expired") { await rejections.add($0) }

        await #expect(throws: CreatorAPIError.signedOut) { try await api.listIdeas() }
        #expect(await rejections.tokens == ["expired"])
    }

    @Test func noTokenMeansSignedOutWithoutTouchingTheNetwork() async throws {
        let server = StubServer([:])
        await #expect(throws: CreatorAPIError.signedOut) { try await server.api(token: nil).listIdeas() }
        #expect(server.requests.isEmpty)
    }

    @Test(arguments: [
        URLError.Code.notConnectedToInternet, .networkConnectionLost, .timedOut, .cannotFindHost,
    ])
    func networkFailuresBecomeOffline(code: URLError.Code) async throws {
        let server = StubServer(["GET /api/v1/dashboard": .failure(code)])
        await #expect(throws: CreatorAPIError.offline) { try await server.api().dashboardSnapshot() }
    }

    @Test func statusCodesMapToCalmErrors() async throws {
        let server = StubServer([
            "GET /api/v1/scripts/gone": .json(404, #"{"error":"Not found"}"#),
            "PATCH /api/v1/ideas/i1": .json(400, #"{"error":"Title can't be empty"}"#),
            "GET /api/v1/health-score": .json(500, #"{"error":"Server error"}"#),
        ])
        let api = server.api()
        let idea = Idea(id: "i1", title: "", createdAt: .now, updatedAt: .now)

        await #expect(throws: CreatorAPIError.notFound) { try await api.getScript(id: "gone") }
        await #expect(throws: CreatorAPIError.invalid("Title can't be empty")) { try await api.updateIdea(idea) }
        await #expect(throws: CreatorAPIError.server(status: 500)) { try await api.healthScore() }
    }

    @Test func jsonTheAppCantReadIsAnUnexpectedResponse() async throws {
        let server = StubServer([
            "GET /api/v1/ideas": .json(200, #"{"ideas":[]}"#),  // wrapped, not a bare array
            "GET /api/v1/pipeline": .json(200, #"[{"id":"c1","title":"Card","status":"archived"}]"#),
        ])
        let api = server.api()
        await #expect(throws: CreatorAPIError.unexpectedResponse) { try await api.listIdeas() }
        await #expect(throws: CreatorAPIError.unexpectedResponse) { try await api.listPipeline() }
    }

    @Test func everyErrorHasAMessageForTheUser() {
        let errors: [CreatorAPIError] = [
            .notFound, .invalid("Check it"), .signedOut, .offline, .server(status: 503),
            .unexpectedResponse, .notAvailableYet,
        ]
        for error in errors {
            #expect(error.errorDescription?.isEmpty == false)
        }
    }

    /// Until prompt 32 wires the team routes, these say so instead of
    /// faking data, and never hit the network.
    @Test func teamMethodsAreNotAvailableYet() async throws {
        let server = StubServer([:])
        let api = server.api()
        await #expect(throws: CreatorAPIError.notAvailableYet) { try await api.listRooms() }
        await #expect(throws: CreatorAPIError.notAvailableYet) { try await api.listContributions(roomID: "r1") }
        await #expect(throws: CreatorAPIError.notAvailableYet) { try await api.listHandoffs(roomID: "r1") }
        await #expect(throws: CreatorAPIError.notAvailableYet) { try await api.listMemory() }
        #expect(server.requests.isEmpty)
    }
}
