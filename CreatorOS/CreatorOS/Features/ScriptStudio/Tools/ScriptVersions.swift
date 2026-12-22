//
//  ScriptVersions.swift
//  CreatorOS
//
//  Version history for Script Studio. Every save keeps a snapshot of the
//  script on this iPhone (newest 50 per script), so any earlier version can
//  be previewed and restored. Restoring is itself a change: the current
//  text is kept as a version first, so nothing is ever lost.
//
//  Snapshots are files in Application Support/ScriptVersions/<owner>, read
//  and written by an actor, off the main thread. The account's versions
//  are deleted with the rest of its data on sign-out.
//

import Foundation

nonisolated struct ScriptVersion: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let savedAt: Date
    let script: Script

    /// Shown in the list: the first words of the first section with text.
    var preview: String {
        let first = script.readableSections.first?.text ?? ""
        let words = first.split(whereSeparator: \.isWhitespace)
        let limit = 12
        let start = words.prefix(limit).joined(separator: " ")
        return words.count > limit ? start + "…" : start
    }

    /// Same title and text: saving it again would add nothing.
    func hasSameContent(as other: Script) -> Bool {
        script.title == other.title && ScriptSection.allCases.allSatisfy {
            script[keyPath: $0.text] == other[keyPath: $0.text]
        }
    }
}

actor ScriptVersionStore {

    /// Snapshots kept per script; older ones are deleted.
    static let keepNewest = 50

    /// Signed-out scripts and account scripts are kept apart, like the
    /// local store.
    enum Owner: String, Sendable {
        case device, account
    }

    static let device = ScriptVersionStore(folder: rootFolder.appending(path: Owner.device.rawValue, directoryHint: .isDirectory))
    static let account = ScriptVersionStore(folder: rootFolder.appending(path: Owner.account.rawValue, directoryHint: .isDirectory))

    static var rootFolder: URL {
        URL.applicationSupportDirectory.appending(path: "ScriptVersions", directoryHint: .isDirectory)
    }

    nonisolated static func store(isDeviceOnly: Bool) -> ScriptVersionStore {
        isDeviceOnly ? device : account
    }

    let folder: URL
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(folder: URL) {
        self.folder = folder
        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601
    }

    /// Newest first.
    func versions(of scriptID: Script.ID) -> [ScriptVersion] {
        guard let data = try? Data(contentsOf: url(for: scriptID)),
              let versions = try? decoder.decode([ScriptVersion].self, from: data) else { return [] }
        return versions.sorted { $0.savedAt > $1.savedAt }
    }

    /// Keeps a snapshot, unless it matches the newest one. Returns whether
    /// anything was added.
    @discardableResult
    func record(_ script: Script, at date: Date = .now) -> Bool {
        var versions = versions(of: script.id)
        if let newest = versions.first, newest.hasSameContent(as: script) { return false }
        versions.insert(ScriptVersion(id: UUID(), savedAt: date, script: script), at: 0)
        write(Array(versions.prefix(Self.keepNewest)), for: script.id)
        return true
    }

    /// A script made offline got the server's id: its versions follow.
    func moveVersions(from oldID: Script.ID, to newID: Script.ID) {
        guard oldID != newID else { return }
        let moved = versions(of: oldID)
        guard !moved.isEmpty else { return }
        let merged = (versions(of: newID) + moved).sorted { $0.savedAt > $1.savedAt }
        write(Array(merged.prefix(Self.keepNewest)), for: newID)
        try? FileManager.default.removeItem(at: url(for: oldID))
    }

    /// Everything this store holds (sign-out of the account).
    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }

    private func write(_ versions: [ScriptVersion], for scriptID: Script.ID) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try encoder.encode(versions).write(to: url(for: scriptID), options: [.atomic, .completeFileProtection])
        } catch {
            // Versions are a convenience; a failed write never blocks saving.
        }
    }

    /// One file per script. Ids come from the server or this app, so they
    /// are encoded to stay a single safe file name.
    private func url(for scriptID: Script.ID) -> URL {
        let name = scriptID.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? UUID().uuidString
        return folder.appending(path: "\(name).json")
    }
}
