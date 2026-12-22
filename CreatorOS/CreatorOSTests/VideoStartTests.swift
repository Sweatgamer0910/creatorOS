//
//  VideoStartTests.swift
//  CreatorOSTests
//
//  The path from a saved idea to a script and a Pipeline card, offline
//  first: local ids that become server ids with every link following,
//  parents syncing before their children, and never a second card or
//  script for one idea. The "server" is MockCreatorAPI behind a network
//  switch (SwitchableRemote, in LocalStoreTests.swift); like the real one,
//  it refuses a link to something it doesn't have.
//

import Foundation
import Testing
@testable import CreatorOS

@MainActor
@Suite struct VideoStartTests {

    let server = SwitchableRemote()
    let store = LocalStore(owner: .account, location: .inMemory)
    let desk = TeamDesk()
    let engine = UnavailableTeamEngine(availability: .deviceNotEligible)

    func makeAPI() -> CachedCreatorAPI {
        CachedCreatorAPI(store: store, remote: server, passthrough: server)
    }

    /// Reads every kind once while online, so later reads come from the store.
    func pullEverything(_ api: CachedCreatorAPI) async throws {
        _ = try await api.listIdeas()
        _ = try await api.listScripts()
        _ = try await api.listPipeline()
        _ = try await api.listRooms()
    }

    // MARK: The whole path, offline

    /// Airplane mode: save an idea, start its script, write a hook, see the
    /// card. Back online, one sync sends each thing once, with every link
    /// on the server's ids.
    @Test func ideaScriptAndCardMadeOfflineSyncOnceWithEveryLink() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        let cardsBefore = try await server.base.listPipeline().count
        await server.setOnline(false)

        let idea = try await api.createIdea(NewIdea(title: "Desk tour"))
        let room = try #require(await desk.openRoom(for: idea, api: api, engine: engine))
        var script = try await desk.startScript(for: idea, api: api)
        script.hook = "This desk cost less than your phone."
        _ = try await api.updateScript(script)

        // Everything is on the phone, under local ids.
        let card = try #require(try await api.listPipeline().first { $0.ideaId == idea.id })
        #expect(card.status == .idea)
        #expect(card.scriptId == script.id)
        let localRoom = try await api.getRoom(id: room.id)
        #expect(localRoom.contentItemID == card.id)
        #expect(localRoom.scriptID == script.id)
        #expect([idea.id, script.id, card.id, room.id].allSatisfy(LocalStore.isLocalID))

        await server.setOnline(true)
        await api.sync()

        let serverIdea = try #require(try await server.base.listIdeas().first { $0.title == "Desk tour" })
        let serverScripts = try await server.base.listScripts().filter { $0.ideaId == serverIdea.id }
        let serverCards = try await server.base.listPipeline().filter { $0.ideaId == serverIdea.id }
        let serverRooms = try await server.base.listRooms().filter { $0.ideaID == serverIdea.id }
        #expect(serverScripts.count == 1)
        #expect(serverCards.count == 1)
        #expect(serverRooms.count == 1)
        #expect(try await server.base.listPipeline().count == cardsBefore + 1)

        let serverScript = try #require(serverScripts.first)
        let serverCard = try #require(serverCards.first)
        let serverRoom = try #require(serverRooms.first)
        #expect(serverScript.hook == "This desk cost less than your phone.")
        #expect(serverCard.scriptId == serverScript.id)
        #expect(serverRoom.scriptID == serverScript.id)
        #expect(serverRoom.contentItemID == serverCard.id)
        #expect(store.pendingRecords().isEmpty)

        // A second sync sends nothing new.
        let sent = server.log.all
        await api.sync()
        #expect(server.log.all == sent)
        #expect(sent.filter { $0 == "createContentItem" }.count == 1)
        #expect(sent.filter { $0 == "createScript" }.count == 1)
    }

    // MARK: Id re-linking

    @Test func everyLinkFollowsALocalIDToTheServerID() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)

        let idea = try await api.createIdea(NewIdea(title: "Links"))
        let script = try await api.createScript(title: "Links", ideaID: idea.id)
        let card = try await api.createContentItem(title: "Links", ideaID: idea.id, scriptID: script.id)
        let room = try await api.createRoom(NewVideoRoom(
            title: "Links", ideaID: idea.id, scriptID: script.id, contentItemID: card.id
        ))

        await server.setOnline(true)
        await api.sync()

        let ideaID = store.resolve(idea.id)
        let scriptID = store.resolve(script.id)
        let cardID = store.resolve(card.id)
        #expect(![ideaID, scriptID, cardID, store.resolve(room.id)].contains(where: LocalStore.isLocalID))

        // In the store…
        #expect(store.value(.script, id: scriptID, as: Script.self)?.ideaId == ideaID)
        let storedCard = try #require(store.value(.contentItem, id: cardID, as: ContentItem.self))
        #expect(storedCard.ideaId == ideaID)
        #expect(storedCard.scriptId == scriptID)
        let storedRoom = try #require(store.value(.room, id: room.id, as: VideoRoom.self))
        #expect(storedRoom.ideaID == ideaID)
        #expect(storedRoom.scriptID == scriptID)
        #expect(storedRoom.contentItemID == cardID)

        // …and on the server.
        let serverRoom = try await server.base.getRoom(id: storedRoom.id)
        #expect(serverRoom.contentItemID == cardID)
        #expect(serverRoom.scriptID == scriptID)
    }

    @Test func aSaveWithAStaleLocalIDLandsOnTheServerRecord() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)
        let script = try await api.createScript(title: "Open editor", ideaID: nil)
        await server.setOnline(true)
        await api.sync()

        // An editor opened before the sync still holds the local id.
        var stale = script
        stale.hook = "Written after it synced."
        let saved = try await api.updateScript(stale)

        #expect(saved.id == store.resolve(script.id))
        #expect(!LocalStore.isLocalID(saved.id))
        #expect(store.values(.script, as: Script.self).filter { $0.title == "Open editor" }.count == 1)
        await api.sync()
        #expect(try await server.base.getScript(id: saved.id).hook == "Written after it synced.")
    }

    @Test func theEditorCarriesOnUnderTheServerID() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)
        let script = try await api.createScript(title: "Editor", ideaID: nil)
        let versions = ScriptVersionStore(folder: URL.temporaryDirectory.appending(path: "VideoStartTests-\(UUID().uuidString)"))
        let editor = ScriptEditorModel(script: script, api: api, versions: versions, onSaved: { _ in })
        editor.draft.hook = "Written offline"
        editor.draftChanged()
        await editor.saveNow()

        await server.setOnline(true)
        await api.sync()

        editor.draft.hook = "Written online"
        editor.draftChanged()
        await editor.saveNow()

        let serverID = store.resolve(script.id)
        #expect(editor.draft.id == serverID)
        #expect(await versions.versions(of: script.id).isEmpty)
        #expect(await versions.versions(of: serverID).map(\.script.hook) == ["Written online", "Written offline"])
    }

    // MARK: Sync order

    @Test func parentsSyncBeforeTheirChildrenWhateverOrderTheyWereMade() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)

        // Made child first: the card, then its idea's script, then the
        // card is linked to the script.
        let idea = try await api.createIdea(NewIdea(title: "Order"))
        let card = try await api.createContentItem(title: "Order", ideaID: idea.id, scriptID: nil)
        _ = try await api.createRoom(NewVideoRoom(title: "Order", ideaID: idea.id, contentItemID: card.id))
        let script = try await api.createScript(title: "Order", ideaID: idea.id)
        _ = try await api.linkContentItem(id: card.id, ideaID: idea.id, scriptID: script.id)

        #expect(store.pendingRecords().map(\.kind) == [.idea, .script, .contentItem, .room])

        await server.setOnline(true)
        await api.sync()

        #expect(server.log.all == ["createIdea", "createScript", "createContentItem", "createRoom"])
        let serverCard = try #require(try await server.base.listPipeline().first { $0.title == "Order" })
        #expect(serverCard.scriptId == store.resolve(script.id))
        #expect(store.pendingRecords().isEmpty)
    }

    @Test func aChildWaitsWhileItsParentIsUnsent() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)

        let script = try await api.createScript(title: "Parent", ideaID: nil)
        let card = try await api.createContentItem(title: "Child", ideaID: nil, scriptID: script.id)
        let cardRecord = try #require(store.record(.contentItem, id: card.id))

        #expect(!store.prepareLinks(of: cardRecord))
    }

    @Test func aLinkToSomethingDeletedBeforeItSyncedIsDropped() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        await server.setOnline(false)

        let idea = try await api.createIdea(NewIdea(title: "Gone"))
        let card = try await api.createContentItem(title: "Still here", ideaID: idea.id, scriptID: nil)
        try await api.deleteIdea(id: idea.id)

        await server.setOnline(true)
        await api.sync()

        let serverCard = try #require(try await server.base.listPipeline().first { $0.title == "Still here" })
        #expect(serverCard.ideaId == nil)
        #expect(store.resolve(card.id) == serverCard.id)
        #expect(store.pendingRecords().isEmpty)
    }

    // MARK: No duplicates

    @Test func anIdeaGetsOneCardHoweverManyTimesItsAsked() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        let idea = try await api.createIdea(NewIdea(title: "Only one"))

        // At the same time, as when the room opens while Start Script runs.
        async let first = desk.card(forIdea: idea.id, title: idea.title, api: api)
        async let second = desk.card(forIdea: idea.id, title: idea.title, api: api)
        let (a, b) = try await (first, second)
        #expect(a.id == b.id)

        // And one after another, through every way in.
        await desk.openRoom(for: idea, api: api, engine: engine)
        await desk.openRoom(for: idea, api: api, engine: engine)
        try await desk.addToPipeline(idea, api: api)
        _ = try await desk.startScript(for: idea, api: api)
        _ = try await desk.startScript(for: idea, api: api)

        #expect(try await api.listPipeline().filter { $0.ideaId == idea.id }.count == 1)
        #expect(try await api.listScripts().filter { $0.ideaId == idea.id }.count == 1)
        #expect(try await api.listRooms().filter { $0.ideaID == idea.id }.count == 1)
    }

    @Test func aCardLinkedOnlyThroughTheRoomCounts() async throws {
        let api = makeAPI()
        try await pullEverything(api)
        let idea = try await api.createIdea(NewIdea(title: "Through the room"))
        let card = try await api.createContentItem(title: "Through the room", ideaID: nil, scriptID: nil)
        _ = try await api.createRoom(NewVideoRoom(title: "Through the room", ideaID: idea.id, contentItemID: card.id))

        let found = try await desk.addToPipeline(idea, api: api)

        #expect(found.id == card.id)
        #expect(try await api.listPipeline().filter { $0.title == "Through the room" }.count == 1)
    }

    @Test func aSavedIdeaGetsItsCardInTheIdeaStageLinkedToItsRoom() async throws {
        let api = MockCreatorAPI(latency: .zero, ideas: [])
        let idea = try await api.createIdea(NewIdea(title: "Fresh"))
        let room = try #require(await desk.openRoom(for: idea, api: api, engine: engine))

        let card = try #require(try await api.listPipeline().first { $0.ideaId == idea.id })
        #expect(card.status == .idea)
        #expect(room.contentItemID == card.id)
        #expect(room.stage == .idea)
    }

    @Test func aBlankScriptHasNoIdeaCardOrRoom() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let cards = try await api.listPipeline().count
        let rooms = try await api.listRooms().count

        let script = try await desk.startBlankScript(api: api)

        #expect(script.ideaId == nil)
        #expect(script.title == TeamDesk.blankScriptTitle)
        #expect(try await api.listPipeline().count == cards)
        #expect(try await api.listRooms().count == rooms)
    }

    @Test func startingAScriptInARoomWithoutAnIdeaLinksTheRoomAndCard() async throws {
        let api = MockCreatorAPI(latency: .zero)
        let card = try await api.createContentItem(title: "Room only", ideaID: nil, scriptID: nil)
        let room = try await api.createRoom(NewVideoRoom(title: "Room only", contentItemID: card.id))

        let script = try await desk.startScript(in: room, api: api)
        let again = try await desk.startScript(in: try await api.getRoom(id: room.id), api: api)

        #expect(again.id == script.id)
        #expect(try await api.getRoom(id: room.id).scriptID == script.id)
        #expect(try await api.listPipeline().first { $0.id == card.id }?.scriptId == script.id)
    }

    // MARK: Upload after sign-in

    @Test func scriptsAndCardsMadeSignedOutUploadWithTheirLinks() async throws {
        let device = LocalStore(owner: .device, location: .inMemory)
        DeviceData.seed(device)
        let deviceAPI = CachedCreatorAPI(store: device, remote: nil, passthrough: MockCreatorAPI(latency: .zero))
        let idea = try await deviceAPI.createIdea(NewIdea(title: "Signed out"))
        await desk.openRoom(for: idea, api: deviceAPI, engine: engine)
        _ = try await desk.startScript(for: idea, api: deviceAPI)
        // A card linked to an idea the account doesn't have: that link
        // can't come along.
        _ = try await deviceAPI.createContentItem(title: "On a sample", ideaID: "sample-only", scriptID: nil)

        let summary = try #require(DeviceData.summary(of: device))
        #expect(summary.ideas == 1)
        #expect(summary.scripts == 1)
        #expect(summary.cards == 2)
        #expect(summary.rooms == 1)

        let api = makeAPI()
        try await pullEverything(api)
        DeviceData.upload(from: device, to: store)
        await api.sync()

        let serverIdea = try #require(try await server.base.listIdeas().first { $0.title == "Signed out" })
        let serverScript = try #require(try await server.base.listScripts().first { $0.ideaId == serverIdea.id })
        let serverCard = try #require(try await server.base.listPipeline().first { $0.ideaId == serverIdea.id })
        #expect(serverCard.scriptId == serverScript.id)
        let onSample = try #require(try await server.base.listPipeline().first { $0.title == "On a sample" })
        #expect(onSample.ideaId == nil)
        #expect(store.pendingRecords().isEmpty)
        #expect(DeviceData.summary(of: device) == nil)
    }
}

// MARK: - What the app sends

@Suite("API creates and links")
struct VideoStartRequestTests {

    @Test func createScriptPostsTitleAndIdea() async throws {
        let server = StubServer(["POST /api/v1/scripts": .json(201, ContractFixtures.script)])
        let script = try await server.api().createScript(title: "Hook first", ideaID: "i1")

        #expect(script.id == "s1")
        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["title"] as? String == "Hook first")
        #expect(body["ideaId"] as? String == "i1")
    }

    @Test func createCardPostsTitleAndLinks() async throws {
        let server = StubServer(["POST /api/v1/pipeline": .json(201, ContractFixtures.item)])
        _ = try await server.api().createContentItem(title: "Card", ideaID: "i1", scriptID: nil)

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body["title"] as? String == "Card")
        #expect(body["ideaId"] as? String == "i1")
        #expect(body["scriptId"] == nil)
    }

    /// Both link keys are always sent; a missing link is an explicit null.
    @Test func linkingACardSendsBothKeysWithNullForNone() async throws {
        let server = StubServer(["PATCH /api/v1/pipeline/c1": .json(200, ContractFixtures.item)])
        _ = try await server.api().linkContentItem(id: "c1", ideaID: nil, scriptID: "s1")

        let body = try #require(server.requests.first?.bodyObject)
        #expect(body.keys.sorted() == ["link"])
        let link = try #require(body["link"] as? [String: Any])
        #expect(link.keys.sorted() == ["ideaId", "scriptId"])
        #expect(link["ideaId"] is NSNull)
        #expect(link["scriptId"] as? String == "s1")
    }
}
