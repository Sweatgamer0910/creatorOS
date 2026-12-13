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
            .unexpectedResponse,
        ]
        for error in errors {
            #expect(error.errorDescription?.isEmpty == false)
        }
    }
}

// MARK: - The team

@Suite("Team API")
struct LiveCreatorAPITeamTests {

    /// 2026-12-12T09:30:00.123Z
    private static let teamDate = Date(timeIntervalSince1970: 1_797_067_800.123)

    private static func isTeamDate(_ date: Date) -> Bool {
        abs(date.timeIntervalSince(teamDate)) < 0.001
    }

    // Rooms

    @Test func roomsDecodeFromABareArrayWithOlderRoomsFilledIn() async throws {
        let server = StubServer(["GET /api/v1/rooms": .json(200, ContractFixtures.rooms)])
        let rooms = try await server.api().listRooms()

        #expect(rooms.map(\.id) == ["r2", "r1", "r3"])

        let inUse = rooms[0]
        #expect(inUse.stage == .filming)
        #expect(inUse.ideaID == "i1")
        #expect(inUse.scriptID == "s1")
        #expect(inUse.contentItemID == "c1")
        #expect(inUse.titleOptions == ["A", "B"])
        #expect(inUse.thumbnailBrief == "Desk, warm light")
        #expect(inUse.researchNotes.map(\.id) == ["n1", "n2"])
        #expect(inUse.researchNotes[0].link == URL(string: "https://example.com/a"))
        #expect(inUse.researchNotes[1].link == nil)
        #expect(Self.isTeamDate(inUse.researchNotes[0].addedAt))
        #expect(inUse.filmingChecklist.map(\.isDone) == [true])
        #expect(Self.isTeamDate(inUse.updatedAt))

        #expect(rooms[1].ideaID == nil)

        let older = rooms[2]
        #expect(older.thumbnailBrief.isEmpty)
        #expect(older.researchNotes.isEmpty)
        #expect(older.filmingChecklist.isEmpty)
    }

    @Test func oneRoomDecodes() async throws {
        let server = StubServer([
            "GET /api/v1/rooms/r2": .json(200, ContractFixtures.roomInUse),
            "GET /api/v1/rooms/gone": .json(404, #"{"error":"Not found"}"#),
        ])
        let api = server.api()
        #expect(try await api.getRoom(id: "r2").title == "Desk setup")
        await #expect(throws: CreatorAPIError.notFound) { try await api.getRoom(id: "gone") }
    }

    @Test func createRoomPostsANewVideoRoomAndDecodesThe201() async throws {
        let server = StubServer(["POST /api/v1/rooms": .json(201, ContractFixtures.room)])
        let note = ResearchNote(id: "n1", text: "Saved", link: URL(string: "https://example.com/a"), addedAt: Self.teamDate)
        let room = try await server.api().createRoom(NewVideoRoom(
            title: "Room", stage: .idea, ideaID: "i1", researchNotes: [note]
        ))

        #expect(room.id == "r1")
        let request = try #require(server.requests.first)
        #expect(request.method == "POST")
        #expect(request.contentType == "application/json")
        let body = try #require(request.bodyObject)
        #expect(body["title"] as? String == "Room")
        #expect(body["stage"] as? String == "idea")
        #expect(body["ideaId"] as? String == "i1")
        let notes = try #require(body["researchNotes"] as? [[String: Any]])
        #expect(notes.first?["addedAt"] as? String == "2026-12-12T09:30:00.123Z")
    }

    @Test func updateRoomSendsTheWholeRoom() async throws {
        let server = StubServer(["PATCH /api/v1/rooms/r2": .json(200, ContractFixtures.roomInUse)])
        let api = server.api()
        let decoded = try await StubServer(["GET /api/v1/rooms/r2": .json(200, ContractFixtures.roomInUse)])
            .api().getRoom(id: "r2")

        let saved = try await api.updateRoom(decoded)

        #expect(saved.id == "r2")
        let body = try #require(server.requests.first?.bodyObject)
        for key in ["title", "stage", "ideaId", "scriptId", "contentItemId", "brief", "titleOptions",
                    "shotList", "thumbnailBrief", "researchNotes", "filmingChecklist"] {
            #expect(body[key] != nil, "PATCH /rooms is missing \(key)")
        }
        let checklist = try #require(body["filmingChecklist"] as? [[String: Any]])
        #expect(checklist.first?["isDone"] as? Bool == true)
        // Dates in the room go back exactly as they came.
        let notes = try #require(body["researchNotes"] as? [[String: Any]])
        #expect(notes.map { $0["addedAt"] as? String } == ["2026-12-12T09:30:00.123Z", "2026-12-12T09:30:00.123Z"])
    }

    @Test(arguments: [
        "2026-12-12T09:30:00.123Z", "2026-12-12T09:30:00.000Z", "2026-12-12T09:30:00.999Z",
        "1969-12-31T23:59:59.500Z",
    ])
    func datesRoundTripToTheMillisecond(_ string: String) throws {
        let date = try Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true))
        #expect(LiveCreatorAPI.iso8601String(date) == string)
    }

    @Test func deleteRoomAcceptsA204() async throws {
        let server = StubServer(["DELETE /api/v1/rooms/r1": .json(204, "")])
        try await server.api().deleteRoom(id: "r1")
        #expect(server.requests.map(\.method) == ["DELETE"])
    }

    // Contributions

    @Test func contributionsDecodeWithTheirLabelsAndTargets() async throws {
        let server = StubServer(["GET /api/v1/rooms/r1/contributions": .json(200, ContractFixtures.contributions)])
        let contributions = try await server.api().listContributions(roomID: "r1")

        #expect(contributions.map(\.id) == ["k1", "k2", "k3"])
        #expect(contributions[0].target == .script(.hook))
        #expect(contributions[0].status == .proposed)
        #expect(Self.isTeamDate(contributions[0].createdAt))

        // The server already downgraded the unsupported Fact.
        #expect(contributions[1].kind == .hypothesis)
        #expect(contributions[1].confidence == .exploratory)

        #expect(contributions[2].kind == .fact)
        #expect(contributions[2].confidence == .high)
        #expect(contributions[2].evidence == ["1,204 views on day 7"])
        #expect(contributions[2].status == .accepted)
    }

    /// Even if a response claimed a Fact with no evidence, the app would
    /// never show it as one.
    @Test func anUnsupportedFactFromTheServerIsStillDowngraded() async throws {
        let claim = ContractFixtures.downgradedFact
            .replacingOccurrences(of: #""kind":"hypothesis","confidence":"exploratory""#, with: #""kind":"fact","confidence":"high""#)
        let server = StubServer(["GET /api/v1/rooms/r1/contributions": .json(200, "[\(claim)]")])
        let contribution = try #require(try await server.api().listContributions(roomID: "r1").first)
        #expect(contribution.kind == .hypothesis)
        #expect(contribution.confidence == .exploratory)
    }

    @Test func createContributionPostsUnderItsRoom() async throws {
        let server = StubServer(["POST /api/v1/rooms/r1/contributions": .json(201, ContractFixtures.downgradedFact)])
        let saved = try await server.api().createContribution(NewContribution(
            roomID: "r1", author: .analyst, kind: .fact, confidence: .high,
            evidence: [], body: "Short titles do better here.", target: .titleOptions
        ))

        #expect(saved.id == "k2")
        #expect(saved.kind == .hypothesis)
        #expect(saved.confidence == .exploratory)
        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["author"] as? String == "analyst")
        #expect(body["target"] as? String == "titleOptions")
        #expect(body["evidence"] as? [String] == [])
    }

    @Test func updateContributionSendsTheWholeContribution() async throws {
        let server = StubServer(["PATCH /api/v1/contributions/k1": .json(200, ContractFixtures.contribution)])
        var contribution = try #require(try await StubServer([
            "GET /api/v1/rooms/r1/contributions": .json(200, "[\(ContractFixtures.contribution)]"),
        ]).api().listContributions(roomID: "r1").first)
        contribution.status = .accepted
        contribution.body = "A colder open."

        _ = try await server.api().updateContribution(contribution)

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["status"] as? String == "accepted")
        #expect(body["body"] as? String == "A colder open.")
        #expect(body["roomId"] as? String == "r1")
        #expect(body["kind"] as? String == "recommendation")
        #expect(body["target"] as? String == "script.hook")
        #expect(body["createdAt"] as? String == "2026-12-12T09:30:00.123Z")
    }

    @Test func deleteContributionAcceptsA204() async throws {
        let server = StubServer(["DELETE /api/v1/contributions/k1": .json(204, "")])
        try await server.api().deleteContribution(id: "k1")
        #expect(server.requests.map(\.path) == ["/api/v1/contributions/k1"])
    }

    // Handoffs

    @Test func handoffsDecodeAndCreateUnderTheirRoom() async throws {
        let server = StubServer([
            "GET /api/v1/rooms/r1/handoffs": .json(200, ContractFixtures.handoffs),
            "POST /api/v1/rooms/r1/handoffs": .json(201, ContractFixtures.handoff),
        ])
        let api = server.api()

        let handoffs = try await api.listHandoffs(roomID: "r1")
        #expect(handoffs.count == 1)
        #expect(handoffs[0].from == .researcher)
        #expect(handoffs[0].to == .writer)
        #expect(handoffs[0].target == .brief)
        #expect(handoffs[0].roomID == "r1")

        let saved = try await api.createHandoff(NewHandoff(roomID: "r1", from: .researcher, to: .writer, target: .brief))
        #expect(saved.id == "h1")
        let body = try #require(server.requests.last?.bodyObject)
        #expect(body["from"] as? String == "researcher")
        #expect(body["to"] as? String == "writer")
    }

    // Channel Memory

    @Test func memoryDecodesWhoWroteEachEntry() async throws {
        let server = StubServer(["GET /api/v1/memory": .json(200, ContractFixtures.memory)])
        let memory = try await server.api().listMemory()

        #expect(memory.map(\.id) == ["m1", "m2"])
        #expect(memory[0].source == .you)
        #expect(memory[0].category == .voice)
        #expect(memory[1].source == .teammate(.analyst))
        #expect(memory[1].category == .lesson)
        #expect(Self.isTeamDate(memory[1].createdAt))
    }

    @Test func memoryCreateUpdateAndDelete() async throws {
        let server = StubServer([
            "POST /api/v1/memory": .json(201, ContractFixtures.memoryEntry),
            "PATCH /api/v1/memory/m1": .json(200, ContractFixtures.memoryEntry),
            "DELETE /api/v1/memory/m1": .json(204, ""),
        ])
        let api = server.api()

        var entry = try await api.createMemoryEntry(NewMemoryEntry(category: .voice, text: "Dry humor"))
        #expect(entry.id == "m1")
        #expect(server.requests[0].bodyObject?["source"] as? String == "you")

        entry.category = .lesson
        _ = try await api.updateMemoryEntry(entry)
        let patch = try #require(server.requests[1].bodyObject)
        #expect(patch["category"] as? String == "lesson")
        #expect(patch["text"] as? String == "Dry humor")

        try await api.deleteMemoryEntry(id: "m1")
        #expect(server.requests.map(\.method) == ["POST", "PATCH", "DELETE"])
    }

    @Test func emptyTeamListsDecode() async throws {
        let server = StubServer([
            "GET /api/v1/rooms": .json(200, "[]"),
            "GET /api/v1/rooms/r1/contributions": .json(200, "[]"),
            "GET /api/v1/rooms/r1/handoffs": .json(200, "[]"),
            "GET /api/v1/memory": .json(200, "[]"),
        ])
        let api = server.api()
        #expect(try await api.listRooms().isEmpty)
        #expect(try await api.listContributions(roomID: "r1").isEmpty)
        #expect(try await api.listHandoffs(roomID: "r1").isEmpty)
        #expect(try await api.listMemory().isEmpty)
    }
}
