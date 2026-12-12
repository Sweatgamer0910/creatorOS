//
//  LiveCreatorAPI.swift
//  CreatorOS
//
//  CreatorAPI against the real backend: https://www.creatoros.onl/api/v1,
//  JSON with ISO-8601 dates, `Authorization: Bearer <token>`.
//
//  Route contract (the web repo implements these, locked by
//  src/app/api/v1/contract.test.ts; bodies and responses are the types in
//  Models.swift, unwrapped, with Prisma field names):
//
//    GET    /ideas                 -> [Idea]
//    POST   /ideas                 NewIdea -> Idea
//    PATCH  /ideas/{id}            Idea -> Idea
//    DELETE /ideas/{id}            -> 204
//    GET    /series                -> [Series]
//    GET    /scripts               -> [Script]
//    GET    /scripts/{id}          -> Script
//    PATCH  /scripts/{id}          Script -> Script
//    GET    /pipeline              -> [ContentItem]
//    PATCH  /pipeline/{id}         {"status": PipelineStatus} -> ContentItem
//    GET    /dashboard             -> DashboardSnapshot
//    GET    /coach/insights        -> [CoachInsight]
//    GET    /health-score          -> HealthScore
//    GET    /videos/published      -> [PublishedVideo]
//
//  What the real JSON looks like, and why it decodes:
//  - Lists are bare arrays; single records are bare objects.
//  - Records carry keys the models don't declare (`series`, `idea`,
//    `script`, `workspaceId`, `createdAt`, `isEstimate`, `_count`…).
//    Synthesized Decodable ignores unknown keys, so they're dropped.
//  - Optional fields arrive as null (`notes`, `dueDate`, `likeCount`…).
//  - Dates are ISO-8601 with milliseconds ("2026-12-11T09:30:00.000Z").
//  - `dashboard.history` is real captures only, oldest first, and may hold a
//    single point (today's totals) until the daily capture has run.
//
//  Errors: 401 = token missing or expired (the app signs out), 404 = not
//  found, 400/422 = validation with {"error": "<message for the user>"}.
//

import Foundation

nonisolated struct LiveCreatorAPI: CreatorAPI {

    private let baseURL: URL
    /// Read on every request, so a token saved or cleared elsewhere is
    /// picked up without rebuilding the client.
    private let token: @Sendable () -> String?
    private let onUnauthorized: @Sendable (_ rejectedToken: String) async -> Void
    private let session: URLSession

    /// Pass a `configuration` only to stub the network (for example with a
    /// URLProtocol in tests).
    init(
        baseURL: URL,
        configuration: URLSessionConfiguration = LiveCreatorAPI.defaultConfiguration(),
        token: @escaping @Sendable () -> String?,
        onUnauthorized: @escaping @Sendable (_ rejectedToken: String) async -> Void
    ) {
        self.baseURL = baseURL
        self.token = token
        self.onUnauthorized = onUnauthorized
        session = URLSession(configuration: configuration)
    }

    // MARK: Idea Lab

    func listIdeas() async throws -> [Idea] {
        try await send("GET", "ideas")
    }

    func createIdea(_ idea: NewIdea) async throws -> Idea {
        try await send("POST", "ideas", body: idea)
    }

    func updateIdea(_ idea: Idea) async throws -> Idea {
        try await send("PATCH", "ideas", idea.id, body: idea)
    }

    func deleteIdea(id: Idea.ID) async throws {
        _ = try await data("DELETE", ["ideas", id], body: nil)
    }

    func listSeries() async throws -> [Series] {
        try await send("GET", "series")
    }

    // MARK: Script Studio

    func listScripts() async throws -> [Script] {
        try await send("GET", "scripts")
    }

    func getScript(id: Script.ID) async throws -> Script {
        try await send("GET", "scripts", id)
    }

    func updateScript(_ script: Script) async throws -> Script {
        try await send("PATCH", "scripts", script.id, body: script)
    }

    // MARK: Pipeline

    func listPipeline() async throws -> [ContentItem] {
        try await send("GET", "pipeline")
    }

    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        try await send("PATCH", "pipeline", id, body: StatusChange(status: status))
    }

    // MARK: Home and Coach

    func dashboardSnapshot() async throws -> DashboardSnapshot {
        try await send("GET", "dashboard")
    }

    func coachInsights() async throws -> [CoachInsight] {
        try await send("GET", "coach", "insights")
    }

    func healthScore() async throws -> HealthScore {
        try await send("GET", "health-score")
    }

    // MARK: The Analyst

    /// Videos published in the last 30 days, newest first, each with
    /// YouTube's public counts as captured (oldest first). The server
    /// refreshes today's capture before answering if it hasn't run yet.
    func listPublishedVideos() async throws -> [PublishedVideo] {
        try await send("GET", "videos", "published")
    }

    // MARK: The team (not live yet)
    //
    // TODO(prompt 32): The web repo now serves these routes; wire them then.
    // Expected
    // shape, matching the rest of /api/v1:
    //   /rooms, /rooms/{id}, /rooms/{id}/contributions, /contributions/{id},
    //   /rooms/{id}/handoffs, /memory, /memory/{id}
    // Bodies and responses are the Models.swift types; Contribution decoding
    // already applies the evidence rule. Rooms carry `researchNotes`
    // ({id, text, link?, addedAt}) and decode fine without it. Until then every call throws
    // `notAvailableYet`, so signed-in screens say so instead of faking data.

    func listRooms() async throws -> [VideoRoom] { throw CreatorAPIError.notAvailableYet }
    func createRoom(_ room: NewVideoRoom) async throws -> VideoRoom { throw CreatorAPIError.notAvailableYet }
    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom { throw CreatorAPIError.notAvailableYet }
    func deleteRoom(id: VideoRoom.ID) async throws { throw CreatorAPIError.notAvailableYet }

    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] {
        throw CreatorAPIError.notAvailableYet
    }
    func createContribution(_ contribution: NewContribution) async throws -> Contribution {
        throw CreatorAPIError.notAvailableYet
    }
    func updateContribution(_ contribution: Contribution) async throws -> Contribution {
        throw CreatorAPIError.notAvailableYet
    }
    func deleteContribution(id: Contribution.ID) async throws { throw CreatorAPIError.notAvailableYet }

    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] { throw CreatorAPIError.notAvailableYet }
    func createHandoff(_ handoff: NewHandoff) async throws -> Handoff { throw CreatorAPIError.notAvailableYet }

    func listMemory() async throws -> [ChannelMemoryEntry] { throw CreatorAPIError.notAvailableYet }
    func createMemoryEntry(_ entry: NewMemoryEntry) async throws -> ChannelMemoryEntry {
        throw CreatorAPIError.notAvailableYet
    }
    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry {
        throw CreatorAPIError.notAvailableYet
    }
    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws { throw CreatorAPIError.notAvailableYet }

    // MARK: Transport

    private struct StatusChange: Encodable {
        let status: PipelineStatus
    }

    private struct ErrorBody: Decodable {
        let error: String
    }

    private func send<Response: Decodable>(_ method: String, _ path: String...) async throws -> Response {
        try decode(try await data(method, path, body: nil))
    }

    private func send<Body: Encodable, Response: Decodable>(
        _ method: String, _ path: String..., body: Body
    ) async throws -> Response {
        let encoded: Data
        do {
            encoded = try Self.encoder.encode(body)
        } catch {
            throw CreatorAPIError.unexpectedResponse
        }
        return try decode(try await data(method, path, body: encoded))
    }

    private func decode<Response: Decodable>(_ data: Data) throws -> Response {
        do {
            return try Self.decoder.decode(Response.self, from: data)
        } catch {
            throw CreatorAPIError.unexpectedResponse
        }
    }

    /// Sends one request and returns the body of a 2xx response. Every
    /// other outcome becomes a CreatorAPIError (or CancellationError).
    private func data(_ method: String, _ path: [String], body: Data?) async throws -> Data {
        guard let token = token() else {
            throw CreatorAPIError.signedOut
        }

        // appending(component:) percent-encodes each segment, "/" included,
        // so an id can never reach a different route.
        let url = path.reduce(baseURL) { $0.appending(component: $1) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        if let body {
            request.httpBody = body
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError {
            throw Self.map(error)
        }
        // Screens treat CancellationError as "nothing went wrong".
        try Task.checkCancellation()

        guard let http = response as? HTTPURLResponse else {
            throw CreatorAPIError.unexpectedResponse
        }
        switch http.statusCode {
        case 200..<300:
            return data
        case 401:
            await onUnauthorized(token)
            throw CreatorAPIError.signedOut
        case 404:
            throw CreatorAPIError.notFound
        case 400, 422:
            let message = (try? Self.decoder.decode(ErrorBody.self, from: data))?.error
            throw CreatorAPIError.invalid(message ?? "That didn't save. Check it and try again.")
        default:
            throw CreatorAPIError.server(status: http.statusCode)
        }
    }

    private static func map(_ error: URLError) -> Error {
        switch error.code {
        case .cancelled:
            CancellationError()
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed,
             .internationalRoamingOff, .timedOut, .cannotFindHost, .cannotConnectToHost,
             .dnsLookupFailed:
            CreatorAPIError.offline
        default:
            CreatorAPIError.unexpectedResponse
        }
    }

    // MARK: Configuration

    /// No cookies (auth is the bearer token alone) and no on-disk cache, so
    /// account data never lands in the app's Caches folder.
    static func defaultConfiguration() -> URLSessionConfiguration {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpShouldSetCookies = false
        configuration.httpCookieAcceptPolicy = .never
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 20
        configuration.httpAdditionalHeaders = ["User-Agent": AppConfig.apiUserAgent]
        return configuration
    }

    /// JavaScript's toISOString() includes milliseconds
    /// ("2026-12-11T09:30:00.000Z"), which JSONDecoder's built-in .iso8601
    /// rejects, so both forms are accepted.
    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = try? Date(string, strategy: fractionalISO8601) {
                return date
            }
            if let date = try? Date(string, strategy: .iso8601) {
                return date
            }
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Expected an ISO-8601 date, got \(string)"
            )
        }
        return decoder
    }()

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(date.formatted(fractionalISO8601))
        }
        return encoder
    }()

    private static let fractionalISO8601 = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
}
