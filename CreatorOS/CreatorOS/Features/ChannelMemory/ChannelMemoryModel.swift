//
//  ChannelMemoryModel.swift
//  CreatorOS
//
//  Everything the team knows about the channel. Every teammate reads all of
//  it before writing, so the creator sees all of it too: nothing is filtered,
//  truncated or kept back (CLAUDE.md, "The team").
//

import Foundation

@Observable
@MainActor
final class ChannelMemoryModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var entries: [ChannelMemoryEntry] = []
    private(set) var phase: Phase = .loading
    /// A failed delete, shown as an alert. Set back to nil to dismiss.
    var errorMessage: String?

    private let api: any CreatorAPI
    private var hasLoaded = false

    init(api: any CreatorAPI) {
        self.api = api
    }

    var isEmpty: Bool { entries.isEmpty }

    /// Every category, in a fixed order, with all of its entries (oldest
    /// first). Categories with nothing in them are left out of the list.
    var sections: [(category: MemoryCategory, entries: [ChannelMemoryEntry])] {
        MemoryCategory.allCases.compactMap { category in
            let matching = entries.filter { $0.category == category }
            return matching.isEmpty ? nil : (category, matching)
        }
    }

    // MARK: Loading

    func loadIfNeeded() async {
        guard !hasLoaded else { return }
        await load()
    }

    func load() async {
        do {
            entries = try await api.listMemory()
            phase = .loaded
            hasLoaded = true
        } catch is CancellationError {
            // Pull to refresh or the screen went away; keep what's shown.
        } catch {
            if hasLoaded {
                errorMessage = Self.message(for: error)
            } else {
                phase = .failed(Self.message(for: error))
            }
        }
    }

    // MARK: Editing

    /// Throws so the editor sheet can show the error itself.
    func add(_ entry: NewMemoryEntry) async throws {
        do {
            entries.append(try await api.createMemoryEntry(entry))
            Haptics.success()
        } catch {
            Haptics.error()
            throw error
        }
    }

    func save(_ entry: ChannelMemoryEntry) async throws {
        do {
            let stored = try await api.updateMemoryEntry(entry)
            if let index = entries.firstIndex(where: { $0.id == stored.id }) {
                entries[index] = stored
            }
            Haptics.success()
        } catch {
            Haptics.error()
            throw error
        }
    }

    /// Removes it right away and puts it back if the server refuses.
    func delete(_ entry: ChannelMemoryEntry) async {
        guard let index = entries.firstIndex(where: { $0.id == entry.id }) else { return }
        entries.remove(at: index)
        do {
            try await api.deleteMemoryEntry(id: entry.id)
        } catch {
            entries.insert(entry, at: min(index, entries.count))
            if !(error is CancellationError) {
                errorMessage = Self.message(for: error)
                Haptics.error()
            }
        }
    }

    /// After the interview saves, show its entries without a refetch.
    func didImport(_ saved: [ChannelMemoryEntry]) {
        entries.append(contentsOf: saved)
        phase = .loaded
        hasLoaded = true
    }

    static func message(for error: Error) -> String {
        (error as? LocalizedError)?.errorDescription ?? "Something went wrong. Try again."
    }
}

extension MemoryCategory {
    /// What each category is for, shown under its section header.
    var explanation: String {
        switch self {
        case .voice: "How you talk. The Writer matches it."
        case .audience: "Who you make videos for."
        case .format: "How your videos are usually built."
        case .lesson: "What has worked, and what you've learned."
        case .avoid: "Things the team should never suggest."
        }
    }

    var systemImage: String {
        switch self {
        case .voice: "waveform"
        case .audience: "person.2"
        case .format: "rectangle.split.3x1"
        case .lesson: "lightbulb"
        case .avoid: "nosign"
        }
    }
}
