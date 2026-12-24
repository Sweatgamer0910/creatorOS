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
//    POST   /scripts               {title, ideaId?} -> 201 Script
//    PATCH  /scripts/{id}          Script -> Script
//    GET    /pipeline              -> [ContentItem]
//    POST   /pipeline              {title, ideaId?, scriptId?} -> 201 ContentItem
//    PATCH  /pipeline/{id}         {"status": PipelineStatus} -> ContentItem
//    PATCH  /pipeline/{id}         {"link": {ideaId, scriptId}} -> ContentItem
//                                  (both keys always sent; null unlinks)
//    PATCH  /pipeline/{id}         {"dueDate": ISO-8601 | null} -> ContentItem
//    PATCH  /pipeline/{id}         {"status", "dueDate"} -> ContentItem
//                                  (dueDate null clears it; a missing key
//                                  would keep the old date, so it's always
//                                  sent)
//    GET    /dashboard             -> DashboardSnapshot
//    GET    /coach/insights        -> [CoachInsight]
//    GET    /health-score          -> HealthScore
//    GET    /videos/published      -> [PublishedVideo]
//
//    The team (src/app/api/v1/team.contract.test.ts):
//    GET    /rooms                 -> [VideoRoom]
//    POST   /rooms                 NewVideoRoom -> 201 VideoRoom
//    GET    /rooms/{id}            -> VideoRoom
//    PATCH  /rooms/{id}            VideoRoom (whole) -> VideoRoom
//    DELETE /rooms/{id}            -> 204 (contributions and handoffs too)
//    GET    /rooms/{id}/contributions   -> [Contribution]
//    POST   /rooms/{id}/contributions   NewContribution -> 201 Contribution
//    PATCH  /contributions/{id}    Contribution (body, status change) -> Contribution
//    DELETE /contributions/{id}    -> 204
//    GET    /rooms/{id}/handoffs   -> [Handoff]
//    POST   /rooms/{id}/handoffs   NewHandoff -> 201 Handoff
//    GET    /memory                -> [ChannelMemoryEntry]
//    POST   /memory                NewMemoryEntry -> 201 ChannelMemoryEntry
//    PATCH  /memory/{id}           entry (category, text change) -> entry
//    DELETE /memory/{id}           -> 204
//    The server applies the evidence rule to contributions, as
//    Contribution's decoding does.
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

    func createScript(title: String, ideaID: Idea.ID?) async throws -> Script {
        try await send("POST", "scripts", body: NewScriptBody(title: title, ideaId: ideaID))
    }

    func updateScript(_ script: Script) async throws -> Script {
        try await send("PATCH", "scripts", script.id, body: script)
    }

    func deleteScript(id: Script.ID) async throws {
        _ = try await data("DELETE", ["scripts", id], body: nil)
    }

    // MARK: Pipeline

    func listPipeline() async throws -> [ContentItem] {
        try await send("GET", "pipeline")
    }

    func createContentItem(title: String, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await send("POST", "pipeline", body: NewCardBody(title: title, ideaId: ideaID, scriptId: scriptID))
    }

    func moveContentItem(id: ContentItem.ID, to status: PipelineStatus) async throws -> ContentItem {
        try await send("PATCH", "pipeline", id, body: StatusChange(status: status))
    }

    func linkContentItem(id: ContentItem.ID, ideaID: Idea.ID?, scriptID: Script.ID?) async throws -> ContentItem {
        try await send("PATCH", "pipeline", id, body: LinkChange(link: CardLink(ideaId: ideaID, scriptId: scriptID)))
    }

    func setDueDate(id: ContentItem.ID, to date: Date?) async throws -> ContentItem {
        try await send("PATCH", "pipeline", id, body: DueDateChange(status: nil, dueDate: date))
    }

    func updateContentItem(id: ContentItem.ID, status: PipelineStatus, dueDate: Date?) async throws -> ContentItem {
        try await send("PATCH", "pipeline", id, body: DueDateChange(status: status, dueDate: dueDate))
    }

    func deleteContentItem(id: ContentItem.ID) async throws {
        _ = try await data("DELETE", ["pipeline", id], body: nil)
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

    // MARK: Video Rooms

    func listRooms() async throws -> [VideoRoom] {
        try await send("GET", "rooms")
    }

    func getRoom(id: VideoRoom.ID) async throws -> VideoRoom {
        try await send("GET", "rooms", id)
    }

    func createRoom(_ room: NewVideoRoom) async throws -> VideoRoom {
        try await send("POST", "rooms", body: room)
    }

    /// Sends the whole room; the server replaces every editable field (a
    /// missing link means unlinked) and ignores id and dates.
    func updateRoom(_ room: VideoRoom) async throws -> VideoRoom {
        try await send("PATCH", "rooms", room.id, body: room)
    }

    /// The server deletes the room's contributions and handoffs with it.
    func deleteRoom(id: VideoRoom.ID) async throws {
        _ = try await data("DELETE", ["rooms", id], body: nil)
    }

    // MARK: Contributions

    func listContributions(roomID: VideoRoom.ID) async throws -> [Contribution] {
        try await send("GET", "rooms", roomID, "contributions")
    }

    /// The server re-applies the evidence rule, and Contribution's decoding
    /// applies it again, so a Fact without evidence comes back as an
    /// exploratory Hypothesis either way.
    func createContribution(_ contribution: NewContribution) async throws -> Contribution {
        try await send("POST", "rooms", contribution.roomID, "contributions", body: contribution)
    }

    /// Sends the whole contribution; only `body` and `status` change.
    func updateContribution(_ contribution: Contribution) async throws -> Contribution {
        try await send("PATCH", "contributions", contribution.id, body: contribution)
    }

    func deleteContribution(id: Contribution.ID) async throws {
        _ = try await data("DELETE", ["contributions", id], body: nil)
    }

    // MARK: Handoffs

    func listHandoffs(roomID: VideoRoom.ID) async throws -> [Handoff] {
        try await send("GET", "rooms", roomID, "handoffs")
    }

    func createHandoff(_ handoff: NewHandoff) async throws -> Handoff {
        try await send("POST", "rooms", handoff.roomID, "handoffs", body: handoff)
    }

    // MARK: Channel Memory

    func listMemory() async throws -> [ChannelMemoryEntry] {
        try await send("GET", "memory")
    }

    func createMemoryEntry(_ entry: NewMemoryEntry) async throws -> ChannelMemoryEntry {
        try await send("POST", "memory", body: entry)
    }

    /// Sends the whole entry; only `category` and `text` change.
    func updateMemoryEntry(_ entry: ChannelMemoryEntry) async throws -> ChannelMemoryEntry {
        try await send("PATCH", "memory", entry.id, body: entry)
    }

    func deleteMemoryEntry(id: ChannelMemoryEntry.ID) async throws {
        _ = try await data("DELETE", ["memory", id], body: nil)
    }

    // MARK: Transport

    private struct StatusChange: Encodable {
        let status: PipelineStatus
    }

    /// Optional keys are left out when nil (the server treats a missing
    /// link as none).
    struct NewScriptBody: Encodable {
        let title: String
        let ideaId: String?
    }

    struct NewCardBody: Encodable {
        let title: String
        let ideaId: String?
        let scriptId: String?
    }

    /// `dueDate` is always written, as null when clearing: synthesized
    /// Codable leaves nil keys out, and the server reads a missing key as
    /// "keep the old date". `status` is left out when nil.
    struct DueDateChange: Encodable {
        let status: PipelineStatus?
        let dueDate: Date?

        enum CodingKeys: String, CodingKey { case status, dueDate }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encodeIfPresent(status, forKey: .status)
            try container.encode(dueDate, forKey: .dueDate)
        }
    }

    struct LinkChange: Encodable {
        let link: CardLink
    }

    /// Both keys are always sent: an explicit null unlinks, and a missing
    /// key would be refused.
    struct CardLink: Encodable {
        let ideaId: String?
        let scriptId: String?

        enum CodingKeys: String, CodingKey { case ideaId, scriptId }

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            try container.encode(ideaId, forKey: .ideaId)
            try container.encode(scriptId, forKey: .scriptId)
        }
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
            try container.encode(iso8601String(date))
        }
        return encoder
    }()

    /// "2026-12-12T09:30:00.123Z", rounded to the millisecond. The format
    /// style truncates, and a decoded ".123" is stored as 0.12299…, so
    /// formatting it directly would send ".122" back: dates sent in a whole
    /// room (research notes) would drift a millisecond on every save.
    static func iso8601String(_ date: Date) -> String {
        let milliseconds = Int64((date.timeIntervalSince1970 * 1000).rounded())
        let (seconds, fraction) = milliseconds.quotientAndRemainder(dividingBy: 1000)
        let (wholeSeconds, remainder) = fraction < 0 ? (seconds - 1, fraction + 1000) : (seconds, fraction)
        let whole = Date(timeIntervalSince1970: TimeInterval(wholeSeconds)).formatted(.iso8601)
        // .iso8601 ends in "Z" (UTC); put the milliseconds before it.
        return whole.dropLast() + "." + String(format: "%03lld", remainder) + "Z"
    }

    private static let fractionalISO8601 = Date.ISO8601FormatStyle(includingFractionalSeconds: true)
}
