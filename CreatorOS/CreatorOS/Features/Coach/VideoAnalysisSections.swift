//
//  VideoAnalysisSections.swift
//  CreatorOS
//
//  The Analyst's screen for one video, in order: the hero, the comparison
//  in words with two bars on one scale, likes and comments as rows, the
//  captures chart, links onward, and the method behind one row. Every
//  number comes from YouTube's captures through VideoComparison and
//  VideoReadout; nothing here is a score, ratio or percentage.
//

import SwiftUI

// MARK: - Hero

/// The title, when it was published, and its views with "as of".
struct VideoHero: View {
    let video: PublishedVideo

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text(video.title)
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            Text("Published \(video.publishedAt.formatted(date: .long, time: .omitted))")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            if let latest = video.latest {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(VideoReadout.count(latest.viewCount, .views))
                        .font(Theme.Font.metric)
                        .foregroundStyle(Theme.Palette.text)
                    Text("As of \(latest.capturedAt.formatted(date: .abbreviated, time: .shortened))")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                .padding(.top, Theme.Space.sm)
                .accessibilityElement(children: .combine)
            } else {
                Text("No views reported yet. YouTube's counts show here after the first capture, usually within a day.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Comparison

/// The first-7-days comparison, in words first. Designed states for a video
/// too new to compare and one with no day-7 capture.
struct ComparisonSection: View {
    let model: VideoAnalysisModel

    private var views: MetricComparison? { model.comparisons.first { $0.metric == .views } }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("First \(VideoComparison.windowDays) Days")
            if let ready = model.comparisonDate, ready > .now {
                ComparisonNote(
                    systemImage: "calendar",
                    text: "This video isn't \(VideoComparison.windowDays) days old yet. Its comparison with your earlier videos appears on \(ready.formatted(.dateTime.month(.wide).day()))."
                )
            } else if model.comparisons.isEmpty {
                ComparisonNote(
                    systemImage: "calendar.badge.exclamationmark",
                    text: "There's no capture from this video's day \(VideoComparison.windowDays), so there's nothing fair to compare. The counts below are YouTube's latest."
                )
            } else if let views {
                InsightBadge(kind: .fact, confidence: .high)
                Text(VideoReadout.sentence(views))
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                if let bars = VideoReadout.bars(views), let average = views.average {
                    ComparisonBars(views: views, average: average, lengths: bars)
                }
            }
            RowGroup(VideoReadout.rows(for: model.video, comparisons: model.comparisons), id: \.self) { row in
                MetricRow(row: row)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct ComparisonNote: View {
    let systemImage: String
    let text: String

    var body: some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: systemImage).accessibilityHidden(true)
        }
        .font(Theme.Font.body)
        .foregroundStyle(Theme.Palette.textMuted)
    }
}

/// This video and the average, as two bars on one scale. Lengths only.
private struct ComparisonBars: View {
    let views: MetricComparison
    let average: Int
    let lengths: (video: Double, average: Double)

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            bar("This video", value: views.value, length: lengths.video,
                tint: views.value > average ? Theme.Palette.teal : Theme.Palette.text)
            bar("Your average", value: average, length: lengths.average, tint: Theme.Palette.textMuted)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("This video: \(VideoReadout.count(views.value, .views)). Your average: \(VideoReadout.count(average, .views)).")
    }

    private func bar(_ label: String, value: Int, length: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                Spacer(minLength: Theme.Space.sm)
                Text(value.formatted()).monospacedDigit()
            }
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
            GeometryReader { geometry in
                Capsule()
                    .fill(tint)
                    .frame(width: max(geometry.size.width * length, Theme.Size.comparisonBar))
            }
            .frame(height: Theme.Size.comparisonBar)
        }
    }
}

/// Likes or comments: compared, hidden by YouTube, or the latest count.
private struct MetricRow: View {
    let row: VideoReadout.Row

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
            Image(systemName: systemImage)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(title)
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(text)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }

    private var metric: VideoMetric {
        switch row {
        case .compared(let comparison): comparison.metric
        case .hidden(let metric), .latest(let metric, _, _), .none(let metric): metric
        }
    }

    private var title: String { metric.label }

    private var systemImage: String {
        if case .hidden = row { return "eye.slash" }
        return metric == .likes ? "hand.thumbsup" : "text.bubble"
    }

    private var text: String {
        switch row {
        case .compared(let comparison):
            return VideoReadout.sentence(comparison)
        case .hidden:
            return "Hidden on YouTube for this video, so there's nothing to show or compare."
        case .latest(let metric, let value, let date):
            return "\(VideoReadout.count(value, metric)) as of \(date.formatted(date: .abbreviated, time: .shortened))."
        case .none:
            return "Not reported yet."
        }
    }
}

// MARK: - Chart

/// Views at each capture, on channel detail's chart, with the same scrubbing.
struct VideoCapturesSection: View {
    let video: PublishedVideo
    @State private var scrubbed: ChannelSeries.Point?

    private var points: [ChannelSeries.Point] { VideoReadout.points(video) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Views Over Time")
            if points.count >= 2, let window = VideoReadout.window(video), let latest = points.last {
                let shown = scrubbed ?? latest
                Text("\(VideoReadout.count(shown.value, .views)) \(scrubbed == nil ? "as of" : "on") \(shown.date.formatted(date: .abbreviated, time: .shortened))")
                    .font(Theme.Font.bodyLarge.monospacedDigit())
                    .foregroundStyle(Theme.Palette.text)
                    .numericChange(Double(shown.value))
                ChannelChart(
                    points: points, metric: .views, window: window,
                    publishDays: [], scrubbed: $scrubbed, onOpenVideo: { _ in }
                )
            } else {
                Text("A chart appears after YouTube's second capture of this video, usually the next day.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Links and method

/// Where to go from here: the video's room, a new idea, and how the numbers
/// are worked out.
struct VideoLinksSection: View {
    let room: VideoRoom?
    let onOpenRoom: (VideoRoom) -> Void
    let onStartIdea: () -> Void
    let onShowMethod: () -> Void

    private enum Link: Hashable { case room, idea, method }

    private var links: [Link] { room == nil ? [.idea, .method] : [.room, .idea, .method] }

    var body: some View {
        RowGroup(links, id: \.self) { link in
            switch link {
            case .room:
                if let room {
                    row("Open the Video Room", detail: room.title, systemImage: "door.left.hand.open") { onOpenRoom(room) }
                }
            case .idea:
                row("Start an Idea from This Video", detail: nil, systemImage: "lightbulb", action: onStartIdea)
            case .method:
                row("How This Is Worked Out", detail: nil, systemImage: "info.circle", action: onShowMethod)
            }
        }
    }

    private func row(_ title: String, detail: String?, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: systemImage)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(title)
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                    if let detail {
                        Text(detail)
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

/// Every fact about the method, kept in one place.
struct VideoMethodSheet: View {
    let video: PublishedVideo
    @Environment(\.dismiss) private var dismiss

    private var facts: [String] {
        let days = VideoComparison.windowDays
        var facts = [
            "YouTube's counts, straight from YouTube. Nothing added or adjusted. Each one says when it was captured (\"as of\").",
            "The comparison uses each video's count on day \(days): the first capture between day \(days) and \(VideoComparison.windowSlackHours) hours later, so every video is compared at the same age.",
            "It's averaged over up to your last \(VideoComparison.previousCount) videos published before this one. An average needs at least \(VideoComparison.minimumCompared) of them with a day-\(days) number.",
            "Simple math on YouTube's numbers: a count, an average and a difference. Not a score, and no percentages or ratios.",
            "The bars are drawn on one scale, so the longer one fills the width.",
            "The chart shows views at each of the \(video.captures.count) captures, placed on the dates they were taken. Only real captures are drawn, and the line breaks where captures are more than \(ChannelSeries.longestDrawnGap) days apart.",
            "Lessons are written from these numbers only, on this iPhone. Keep the ones that ring true; they go to Channel Memory, where the team reads them.",
            "YouTube's numbers are kept for 30 days, as YouTube's policy requires.",
        ]
        if video.latest.map({ $0.likeCount == nil || $0.commentCount == nil }) ?? false {
            facts.append("When likes or comments are turned off for a video, YouTube doesn't share them, so they're shown as hidden and left out of the comparison.")
        }
        return facts
    }

    var body: some View {
        NavigationStack {
            List(facts, id: \.self) { fact in
                Text(fact)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .listRowBackground(Theme.Palette.surface)
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("How This Is Worked Out")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .studioSheet(.full)
        }
    }
}

#Preview("Sections") {
    ScrollView {
        VStack(alignment: .leading, spacing: Theme.Space.xl) {
            VideoHero(video: SampleData.publishedVideos[1])
            VideoCapturesSection(video: SampleData.publishedVideos[1])
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

#Preview("Method") {
    VideoMethodSheet(video: SampleData.publishedVideos[1])
        .preferredColorScheme(.dark)
}
