//
//  ContractFixtures.swift
//  CreatorOSTests
//
//  JSON the real /api/v1 sends, copied from the web repo's contract test
//  (src/app/api/v1/contract.test.ts on main) as it comes out of
//  NextResponse.json: Dates become ISO-8601 strings with milliseconds.
//
//  Where the live route returns more than the contract test's mock (the
//  Prisma `include`s in src/lib/*/actions.ts), the extra keys are added
//  too (`series`, `idea`, `script`, `_count`), because the app must ignore
//  them. If the web contract changes, update these and the models together.
//

enum ContractFixtures {

    /// `now` in the contract test.
    static let now = "2026-12-11T09:30:00.000Z"

    // MARK: Ideas

    /// contract.test.ts `idea`, plus getIdeas()'s `series` include.
    static let idea = """
        {"id":"i1","title":"Idea","notes":null,"seriesId":null,"episodeNumber":null,\
        "createdAt":"\(now)","updatedAt":"\(now)","workspaceId":"w1","series":null}
        """

    /// An idea in a series, as getIdeas() returns it.
    static let ideaInSeries = """
        {"id":"i2","title":"Part 2","notes":"Cold open on the result","seriesId":"se1","episodeNumber":2,\
        "createdAt":"\(now)","updatedAt":"\(now)","workspaceId":"w1","series":{"id":"se1","title":"S"}}
        """

    static let ideas = "[\(idea),\(ideaInSeries)]"

    // MARK: Series

    /// contract.test.ts series list, plus getSeriesList()'s full row.
    static let series = """
        [{"id":"se1","title":"S"},\
        {"id":"se2","title":"Weekly builds","description":null,"cadence":"weekly",\
        "createdAt":"\(now)","updatedAt":"\(now)","workspaceId":"w1","_count":{"ideas":3}}]
        """

    // MARK: Scripts

    /// contract.test.ts `script`, plus getScript()'s `idea` include.
    static let script = """
        {"id":"s1","title":"Script","hook":"","intro":"","body":"","outro":"",\
        "hookComplete":false,"introComplete":false,"bodyComplete":false,"outroComplete":false,\
        "ideaId":null,"createdAt":"\(now)","updatedAt":"\(now)","idea":null}
        """

    static let scripts = "[\(script)]"

    // MARK: Pipeline

    /// contract.test.ts `item`.
    static let item = """
        {"id":"c1","title":"Card","status":"filming","dueDate":null,"ideaId":null,"scriptId":null}
        """

    /// A card as getContentItems() returns it, with its includes.
    static let itemWithLinks = """
        {"id":"c2","title":"Linked","status":"editing","dueDate":"\(now)",\
        "createdAt":"\(now)","updatedAt":"\(now)","workspaceId":"w1","ideaId":"i2","scriptId":"s1",\
        "idea":{"id":"i2","title":"Part 2","episodeNumber":2,"series":{"id":"se1","title":"S"}},\
        "script":{"id":"s1","title":"Script"}}
        """

    static let pipeline = "[\(item),\(itemWithLinks)]"

    // MARK: Channel

    /// contract.test.ts "with a channel": a stored capture, then today's.
    static let dashboard = """
        {"channelTitle":"My Channel","history":[\
        {"capturedAt":"2026-12-10T09:00:00.000Z","subscriberCount":9,"viewCount":180,"videoCount":3,"watchTimeMinutes":null},\
        {"capturedAt":"\(now)","subscriberCount":10,"viewCount":200,"videoCount":3,"watchTimeMinutes":null}]}
        """

    /// The live dashboard before the daily capture has run: today only.
    static let dashboardSinglePoint = """
        {"channelTitle":"My Channel","history":[\
        {"capturedAt":"\(now)","subscriberCount":10,"viewCount":200,"videoCount":3,"watchTimeMinutes":null}]}
        """

    /// contract.test.ts "without a channel".
    static let dashboardNoChannel = #"{"channelTitle":null,"history":[]}"#

    /// contract.test.ts `healthScore`.
    static let healthScore = """
        {"score":70,"label":"Good","summary":"s","isEstimate":true,"type":"pattern","confidence":"medium"}
        """

    /// NO_CHANNEL_HEALTH_SCORE in src/lib/api/channel.ts.
    static let healthScoreNoChannel = """
        {"score":0,"label":"Insufficient Data","summary":"Connect your YouTube channel to see a health score.",\
        "isEstimate":true,"type":"fact","confidence":"high"}
        """

    /// CoachInsight (src/lib/growth-coach/types.ts): evidence and
    /// trendData are optional.
    static let coachInsights = """
        [{"id":"fact-overview","type":"fact","confidence":"high","message":"Your channel has 3 videos."},\
        {"id":"pattern-trend-up","type":"pattern","confidence":"medium","message":"Views are up.",\
        "evidence":"Last 7 days vs first 7 days","trendData":[4,6,5.5,9]}]
        """

    // MARK: Published videos

    /// contract.test.ts `video`.
    static let publishedVideos = """
        [{"id":"dQw4w9WgXcQ","title":"My video","publishedAt":"2026-12-05T15:00:00.000Z","contentItemId":null,\
        "captures":[{"capturedAt":"2026-12-06T09:00:00.000Z","viewCount":120,"likeCount":9,"commentCount":null}]}]
        """
}
