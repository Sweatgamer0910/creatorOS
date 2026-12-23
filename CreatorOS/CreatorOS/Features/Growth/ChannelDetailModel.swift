//
//  ChannelDetailModel.swift
//  CreatorOS
//
//  Channel detail's data: the dashboard's real captures (at most 30 days)
//  and the published videos to mark on the time axis. Opens with what
//  Home or Growth already had, then refreshes.
//

import Foundation

@Observable
@MainActor
final class ChannelDetailModel {

    enum Phase: Equatable {
        case loading
        case loaded
        case failed(String)
    }

    private(set) var history: [ChannelSnapshot]
    private(set) var videos: [PublishedVideo] = []
    private(set) var phase: Phase
    var metric: ChannelSeries.Metric = .views
    /// The longest range offered, until the creator picks another.
    var range: ChannelSeries.Range = .week

    private let api: any CreatorAPI

    init(api: any CreatorAPI, dashboard: DashboardSnapshot?) {
        self.api = api
        history = dashboard?.history ?? []
        phase = dashboard == nil ? .loading : .loaded
        range = ranges.last ?? .week
    }

    // MARK: Derived

    var ranges: [ChannelSeries.Range] { ChannelSeries.availableRanges(history) }
    var points: [ChannelSeries.Point] { ChannelSeries.points(history, metric: metric, range: range) }
    var window: ClosedRange<Date>? { ChannelSeries.window(history, range: range) }
    var latest: ChannelSnapshot? { history.max { $0.capturedAt < $1.capturedAt } }

    var publishDays: [ChannelSeries.PublishDay] {
        guard let window else { return [] }
        return ChannelSeries.publishDays(videos, in: window)
    }

    // MARK: Loading

    func load() async {
        do {
            async let dashboard = api.dashboardSnapshot()
            async let loadedVideos = try? api.listPublishedVideos()
            history = try await dashboard.history
            videos = await loadedVideos ?? videos
            // Keep the chosen range if it's still offered.
            if !ranges.contains(range) { range = ranges.last ?? .week }
            phase = .loaded
        } catch is CancellationError {
            // Left the screen; keep what's shown.
        } catch {
            // With captures already showing, they stay; the refresh failed quietly.
            if phase != .loaded {
                phase = .failed((error as? LocalizedError)?.errorDescription ?? "Your channel's numbers couldn't load.")
            }
        }
    }
}
