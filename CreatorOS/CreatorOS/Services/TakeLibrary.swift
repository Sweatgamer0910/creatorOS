//
//  TakeLibrary.swift
//  CreatorOS
//
//  The takes filmed (or imported) for each Video Room. Video files are big
//  and personal, so they stay on this iPhone: the server has no takes, and
//  nothing here is uploaded. Each owner (signed out, or the account) has its
//  own folder, so signing out wipes the account's takes with the rest of its
//  data and never touches what was filmed while signed out.
//
//    Application Support/Takes/<owner>/index.json   the takes, newest last
//    Application Support/Takes/<owner>/<id>.<ext>   one movie per take
//    Application Support/Takes/<owner>/<id>.words.json   its Take Check
//                                                     transcript, if made
//

import Foundation
import Observation

/// One recording for a room. The duration is read from the movie file, so
/// it's a fact about the take, not an estimate.
nonisolated struct FilmingTake: Identifiable, Codable, Hashable, Sendable {
    enum Source: String, Codable, Sendable {
        case recorded, imported
    }

    let id: String
    var roomID: VideoRoom.ID
    let fileName: String
    let duration: TimeInterval
    let createdAt: Date
    let source: Source
    /// Sections the creator marked this take as the best for. At most one
    /// take per room holds each section.
    var bestFor: Set<ScriptSection> = []
}

extension FilmingTake {
    nonisolated init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        roomID = try c.decode(String.self, forKey: .roomID)
        fileName = try c.decode(String.self, forKey: .fileName)
        duration = try c.decode(TimeInterval.self, forKey: .duration)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        source = try c.decode(Source.self, forKey: .source)
        // Takes saved before Take Check have no marks.
        bestFor = try c.decodeIfPresent(Set<ScriptSection>.self, forKey: .bestFor) ?? []
    }
}

@Observable
@MainActor
final class TakeLibrary {

    static let device = TakeLibrary(folder: rootFolder.appending(path: LocalStore.Owner.device.rawValue))
    static let account = TakeLibrary(folder: rootFolder.appending(path: LocalStore.Owner.account.rawValue))

    static func library(for owner: LocalStore.Owner) -> TakeLibrary {
        switch owner {
        case .device: device
        case .account: account
        }
    }

    /// The library for whoever is using the app right now.
    static var current: TakeLibrary { library(for: AuthSession.shared.store.owner) }

    private static var rootFolder: URL { URL.applicationSupportDirectory.appending(path: "Takes") }

    private(set) var takes: [FilmingTake] = []
    let folder: URL

    /// `folder` only for tests; the app uses `device` and `account`.
    init(folder: URL) {
        self.folder = folder
        takes = Self.loadIndex(in: folder)
    }

    // MARK: Reading

    /// A room's takes, in the order they were filmed.
    func takes(for roomID: VideoRoom.ID) -> [FilmingTake] {
        takes.filter { $0.roomID == roomID }
    }

    func url(for take: FilmingTake) -> URL {
        folder.appending(path: take.fileName)
    }

    /// The room's take marked best for a section, if any.
    func bestTake(for section: ScriptSection, in roomID: VideoRoom.ID) -> FilmingTake? {
        takes.first { $0.roomID == roomID && $0.bestFor.contains(section) }
    }

    // MARK: Best takes

    /// Marks (or unmarks) a take as the room's best for a section. Marking
    /// one take unmarks the room's other take for that section.
    func setBest(_ isBest: Bool, take: FilmingTake, for section: ScriptSection) {
        for index in takes.indices where takes[index].roomID == take.roomID {
            if takes[index].id == take.id {
                if isBest { takes[index].bestFor.insert(section) } else { takes[index].bestFor.remove(section) }
            } else if isBest {
                takes[index].bestFor.remove(section)
            }
        }
        saveIndex()
    }

    // MARK: Transcripts

    /// Take Check's transcript of a take, saved so checking it again is
    /// instant. It stays in this folder, on this iPhone, like the video.
    func transcript(for take: FilmingTake) -> [TimedWord]? {
        guard let data = try? Data(contentsOf: transcriptURL(for: take)) else { return nil }
        return try? JSONDecoder().decode([TimedWord].self, from: data)
    }

    func saveTranscript(_ words: [TimedWord], for take: FilmingTake) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(words).write(to: transcriptURL(for: take), options: [.atomic, .completeFileProtection])
    }

    private func transcriptURL(for take: FilmingTake) -> URL {
        folder.appending(path: "\(take.id).words.json")
    }

    // MARK: Adding

    /// Moves a finished recording (or an imported copy) into the library
    /// and records it for the room. The movie at `movieURL` is moved, not
    /// copied, so pass a file the app owns.
    @discardableResult
    func add(
        movieAt movieURL: URL, to roomID: VideoRoom.ID, duration: TimeInterval, source: FilmingTake.Source
    ) throws -> FilmingTake {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let id = UUID().uuidString.lowercased()
        let fileExtension = movieURL.pathExtension.isEmpty ? "mov" : movieURL.pathExtension.lowercased()
        let fileName = "\(id).\(fileExtension)"
        try FileManager.default.moveItem(at: movieURL, to: folder.appending(path: fileName))

        let take = FilmingTake(
            id: id, roomID: roomID, fileName: fileName,
            duration: duration, createdAt: .now, source: source
        )
        takes.append(take)
        saveIndex()
        return take
    }

    // MARK: Removing

    func delete(_ take: FilmingTake) {
        try? FileManager.default.removeItem(at: url(for: take))
        try? FileManager.default.removeItem(at: transcriptURL(for: take))
        takes.removeAll { $0.id == take.id }
        saveIndex()
    }

    /// The room was deleted: its takes go with it.
    func deleteTakes(for roomID: VideoRoom.ID) {
        for take in takes(for: roomID) {
            try? FileManager.default.removeItem(at: url(for: take))
            try? FileManager.default.removeItem(at: transcriptURL(for: take))
        }
        takes.removeAll { $0.roomID == roomID }
        saveIndex()
    }

    /// Sign-out and account deletion: every take of this owner goes.
    func wipe() {
        try? FileManager.default.removeItem(at: folder)
        takes = []
    }

    /// A room made offline got its server id: its takes follow it.
    func roomIDChanged(from oldID: VideoRoom.ID, to newID: VideoRoom.ID) {
        guard takes.contains(where: { $0.roomID == oldID }) else { return }
        for index in takes.indices where takes[index].roomID == oldID {
            takes[index].roomID = newID
        }
        saveIndex()
    }

    /// Rooms made while signed out were uploaded to the account: their
    /// takes move to the account's library.
    func moveTakes(for roomIDs: Set<VideoRoom.ID>, to other: TakeLibrary) {
        let moving = takes.filter { roomIDs.contains($0.roomID) }
        guard !moving.isEmpty else { return }
        try? FileManager.default.createDirectory(at: other.folder, withIntermediateDirectories: true)
        var moved: Set<String> = []
        for take in moving {
            do {
                try FileManager.default.moveItem(at: url(for: take), to: other.url(for: take))
                try? FileManager.default.moveItem(at: transcriptURL(for: take), to: other.transcriptURL(for: take))
                other.takes.append(take)
                moved.insert(take.id)
            } catch {
                // Left here; it shows again after signing out.
            }
        }
        takes.removeAll { moved.contains($0.id) }
        saveIndex()
        other.saveIndex()
    }

    // MARK: Index

    private var indexURL: URL { folder.appending(path: "index.json") }

    private func saveIndex() {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try JSONEncoder().encode(takes).write(to: indexURL, options: [.atomic, .completeFileProtection])
        } catch {
            // The takes are still in memory for this launch; the next save
            // tries again.
        }
    }

    private static func loadIndex(in folder: URL) -> [FilmingTake] {
        guard let data = try? Data(contentsOf: folder.appending(path: "index.json")),
              let takes = try? JSONDecoder().decode([FilmingTake].self, from: data)
        else { return [] }
        // A take whose file is gone (the user cleared storage) isn't shown.
        return takes.filter { FileManager.default.fileExists(atPath: folder.appending(path: $0.fileName).path()) }
    }
}
