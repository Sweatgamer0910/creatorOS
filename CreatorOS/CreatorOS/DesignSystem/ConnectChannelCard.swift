//
//  ConnectChannelCard.swift
//  CreatorOS
//
//  Stands in for anything that needs YouTube (the health score, channel
//  stats, the Analyst) until a channel is connected. Friendly, says what
//  will appear, and that everything else already works. Connecting happens
//  on creatoros.onl in Safari: Google doesn't allow its sign-in inside an
//  app's web view.
//

import SwiftUI

/// Whether there's a YouTube channel behind the numbers, read from the
/// dashboard (no channel title means none is connected).
enum ChannelConnection: Equatable {
    case connected
    case notConnected
    /// The dashboard couldn't load, so it isn't known.
    case unknown

    init(dashboard: DashboardSnapshot?) {
        guard let dashboard else { self = .unknown; return }
        self = dashboard.channelTitle == nil ? .notConnected : .connected
    }
}

struct ConnectChannelCard: View {
    /// The section this stands in for.
    let title: String
    /// What appears here once the channel is connected.
    let message: String

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                SectionHeader(title)
                Text("Connect your channel to see this")
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(message)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)

            Button {
                openURL(AppConfig.settingsURL)
            } label: {
                Label("Connect on creatoros.onl", systemImage: "safari")
            }
            .buttonStyle(.creatorSecondary)
            .accessibilityHint("Opens your CreatorOS settings in Safari")

            Text("YouTube's sign-in only works in Safari. Once your channel is connected, pull to refresh here.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

extension ConnectChannelCard {
    /// Home: the health score and the channel at a glance.
    static let home = ConnectChannelCard(
        title: "Channel Health and Stats",
        message: "Your health score, subscribers, views and trends come from YouTube. Until then, ideas, scripts, rooms, filming and Take Check all work as usual."
    )

    /// The Analyst, in the Coach tab.
    static let analyst = ConnectChannelCard(
        title: "Published Videos and Insights",
        message: "The Analyst reads YouTube's own counts for each video you publish and compares them with your earlier ones. Everything else in CreatorOS works without it."
    )
}

#Preview("Connect your channel") {
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            ConnectChannelCard.home
            ConnectChannelCard.analyst
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
