//
//  SyncScheduler.swift
//  CreatorOS
//
//  Sends the outgoing queue when the network comes back. The other
//  triggers (an edit, the app becoming active, pull to refresh, stale data)
//  live in CachedCreatorAPI and ContentView.
//

import Foundation
import Network

@MainActor
final class SyncScheduler {

    static let shared = SyncScheduler()

    private let monitor = NWPathMonitor()
    private var wasOnline = true
    private var isStarted = false

    private init() {}

    /// Starts watching the network. Called once at launch.
    func start() {
        guard !isStarted else { return }
        isStarted = true
        // Called on the monitor's queue, not the main actor.
        monitor.pathUpdateHandler = { @Sendable path in
            let isOnline = path.status == .satisfied
            Task { @MainActor in
                SyncScheduler.shared.networkChanged(isOnline: isOnline)
            }
        }
        monitor.start(queue: DispatchQueue(label: "CreatorOS.SyncScheduler"))
    }

    private func networkChanged(isOnline: Bool) {
        defer { wasOnline = isOnline }
        guard isOnline, !wasOnline else { return }
        // Back online: send what was saved while offline.
        Task { await AuthSession.shared.syncNow() }
    }
}
