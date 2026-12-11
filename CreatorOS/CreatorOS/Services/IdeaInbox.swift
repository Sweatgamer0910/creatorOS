//
//  IdeaInbox.swift
//  CreatorOS
//
//  The hand-off between the "Save to CreatorOS" share extension and the
//  app. The extension can't reach the app's data, so it drops each shared
//  idea into an inbox folder in the shared App Group container; the app
//  imports and clears them when it becomes active (IdeaImporter.swift).
//  Once the live API exists, the extension can post straight to it.
//
//  Built into both targets: CreatorOS and ShareExtension. Without the App
//  Group (device builds for now, see AppGroup.swift) `isAvailable` is
//  false and the extension says so instead of failing silently.
//

import Foundation

/// One idea shared from another app, waiting to be imported.
nonisolated struct QueuedIdea: Codable, Identifiable, Hashable, Sendable {
    let id: UUID
    var title: String
    /// The shared link (for example a YouTube video), if there was one.
    var link: URL?
    /// Any shared text that isn't the title or the link.
    var notes: String?
    let sharedAt: Date

    init(title: String, link: URL? = nil, notes: String? = nil, sharedAt: Date = .now) {
        self.id = UUID()
        self.title = title
        self.link = link
        self.notes = notes
        self.sharedAt = sharedAt
    }

    /// Notes for the saved idea: the shared text, then the link.
    var ideaNotes: String? {
        let parts = [notes, link?.absoluteString].compactMap { $0 }.filter { !$0.isEmpty }
        return parts.isEmpty ? nil : parts.joined(separator: "\n\n")
    }
}

nonisolated enum IdeaInbox {
    /// One JSON file per idea, so the extension and the app never write
    /// the same file and a half-written share can't corrupt the others.
    static var directory: URL? {
        AppGroup.containerURL?.appending(path: "IdeaInbox", directoryHint: .isDirectory)
    }

    /// False when this build has no App Group (device builds on the free
    /// developer account).
    static var isAvailable: Bool { directory != nil }

    enum InboxError: LocalizedError {
        case unavailable

        var errorDescription: String? {
            "Saving from the share sheet isn't available in this build yet."
        }
    }

    static func enqueue(_ idea: QueuedIdea) throws {
        guard let directory else { throw InboxError.unavailable }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder.inbox.encode(idea)
        try data.write(to: directory.appending(path: "\(idea.id.uuidString).json"), options: .atomic)
    }

    /// Everything waiting, oldest first. Files that can't be read are
    /// skipped (and left in place) rather than blocking the rest.
    static func pending() -> [(file: URL, idea: QueuedIdea)] {
        guard
            let directory,
            let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        else { return [] }
        return files
            .filter { $0.pathExtension == "json" }
            .compactMap { file in
                guard
                    let data = try? Data(contentsOf: file),
                    let idea = try? JSONDecoder.inbox.decode(QueuedIdea.self, from: data)
                else { return nil }
                return (file, idea)
            }
            .sorted { $0.idea.sharedAt < $1.idea.sharedAt }
    }

    static func remove(_ file: URL) {
        try? FileManager.default.removeItem(at: file)
    }
}

private extension JSONEncoder {
    nonisolated static var inbox: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}

private extension JSONDecoder {
    nonisolated static var inbox: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
