//
//  SyncComponents.swift
//  CreatorOS
//
//  How screens show and follow the local store: a quiet "Waiting to sync"
//  marker on anything the server hasn't got yet, and modifiers that reload
//  a screen when the store changes and sync on pull to refresh.
//

import SwiftUI

extension EnvironmentValues {
    /// The store behind the current API. Nil in previews (MockCreatorAPI),
    /// where nothing is ever waiting to sync.
    @Entry var localStore: LocalStore?
}

/// The marker itself, small and quiet.
struct WaitingToSyncLabel: View {
    var body: some View {
        Label("Waiting to sync", systemImage: "icloud.and.arrow.up")
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
            .labelStyle(.titleAndIcon)
            .accessibilityLabel("Waiting to sync. Saved on this iPhone; it uploads when you're back online.")
    }
}

/// Shows the marker when this record has changes the server hasn't got.
struct PendingSyncBadge: View {
    let kind: RecordKind
    let id: String
    @Environment(\.localStore) private var store

    var body: some View {
        if store?.isPending(kind, id: id) == true {
            WaitingToSyncLabel()
        }
    }
}

extension View {
    /// Reloads when the store changes (a sync brought something new, or
    /// another screen edited it).
    func reloadsOnStoreChange(_ reload: @escaping () async -> Void) -> some View {
        modifier(StoreReloader(reload: reload))
    }

    /// Pull to refresh: sync with the server first, then reload from the
    /// store. Also reloads whenever the store changes.
    func syncRefreshable(_ reload: @escaping () async -> Void) -> some View {
        modifier(SyncRefresher(reload: reload))
    }
}

private struct StoreReloader: ViewModifier {
    let reload: () async -> Void
    @Environment(\.localStore) private var store

    func body(content: Content) -> some View {
        content.onChange(of: store?.revision) {
            Task { await reload() }
        }
    }
}

private struct SyncRefresher: ViewModifier {
    let reload: () async -> Void
    @Environment(\.creatorAPI) private var api

    func body(content: Content) -> some View {
        content
            .refreshable {
                await (api as? CachedCreatorAPI)?.sync()
                await reload()
            }
            .reloadsOnStoreChange(reload)
    }
}

#Preview("Waiting to sync") {
    List {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Studio tour on a $0 budget")
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
            WaitingToSyncLabel()
        }
    }
    .scrollContentBackground(.hidden)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
