//
//  GrowthSections.swift
//  CreatorOS
//
//  The Growth tab's sections, top to bottom: the lead sentence and the
//  views chart, Try Next (the best supported advice in full, the rest as
//  rows), What You've Tried, Published Videos, and What the Numbers Say.
//  Every insight is a row or card that opens InsightDetailSheet.
//

import SwiftUI

// MARK: - Lead

/// One sentence code writes from the real captures, then the views chart
/// in small form with a dot per capture. With captures, tapping opens
/// channel detail.
struct GrowthLead: View {
    let dashboard: DashboardSnapshot?
    /// Signed out: the numbers are samples, and say so.
    let isSample: Bool
    var onOpen: (() -> Void)?

    private var history: [ChannelSnapshot] { dashboard?.history ?? [] }
    private var views: [Double] { history.map { Double($0.viewCount) } }

    var body: some View {
        if let onOpen, !history.isEmpty {
            Button(action: onOpen) {
                lead.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens your channel's numbers")
        } else {
            lead
        }
    }

    private var lead: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Text(GrowthAdvice.headline(history: history) ?? Self.noCaptures)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            if Sparkline.isPlottable(views) {
                Sparkline(
                    values: views,
                    accessibilitySummary: "Views: \(Sparkline.describe(views, noun: "captures"))",
                    showsPoints: true
                )
            }
            if let latest = history.last {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                    // One Text, so it wraps as a sentence at large sizes.
                    Text("Views as of \(latest.capturedAt.formatted(date: .abbreviated, time: .shortened))\(isSample ? " · Sample" : "")")
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if onOpen != nil {
                        Image(systemName: "chevron.right")
                            .fontWeight(.semibold)
                            .accessibilityHidden(true)
                    }
                }
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    static let noCaptures = "YouTube hasn't reported your channel yet. Your first numbers usually arrive within a day of connecting."
}

// MARK: - Try next

/// The open advice, best supported first (GrowthAdvice.tryNext). The first
/// in full with its one next step, the rest as rows.
struct TryNextSection: View {
    let advice: [CoachInsight]
    /// Whether the server returned any insight at all.
    let hasInsights: Bool
    /// Whether everything open has been marked.
    let hasTried: Bool
    let step: (CoachInsight) -> GrowthStep?
    let onOpen: (CoachInsight) -> Void
    let onStep: (GrowthStep) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Try Next")
            if let first = advice.first {
                LeadAdvice(insight: first, step: step(first), onOpen: { onOpen(first) }, onStep: onStep)
                let rest = Array(advice.dropFirst())
                if !rest.isEmpty {
                    RowGroup(rest) { insight in
                        InsightRow(insight: insight) { onOpen(insight) }
                    }
                }
            } else {
                Text(emptyMessage)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Teaches what makes advice appear, never a blank.
    private var emptyMessage: String {
        if !hasInsights {
            return "Advice appears once YouTube has reported a few days of your channel. Until then nothing here is guessed; keep publishing."
        }
        if hasTried {
            return "You've marked all of Growth's advice. New advice appears here when your numbers change."
        }
        return "Nothing to try right now. Growth suggests something when your numbers show a clear change."
    }
}

/// The best supported advice, in full: tap it for the detail; its next
/// step is the screen's one amber action.
private struct LeadAdvice: View {
    let insight: CoachInsight
    let step: GrowthStep?
    let onOpen: () -> Void
    let onStep: (GrowthStep) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Button(action: onOpen) {
                InsightCard(insight: insight)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the evidence, the next step and your progress")
            if let step {
                Button { onStep(step) } label: {
                    Label(step.title, systemImage: step.systemImage)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.creatorPrimary)
                .accessibilityHint(step.hint)
            }
        }
    }
}

// MARK: - Rows

/// One insight as a quiet row: its label, its message, a chevron.
struct InsightRow: View {
    let insight: CoachInsight
    var detail: String?
    let onOpen: () -> Void

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: Theme.Space.sm) {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    InsightBadge(kind: insight.type, confidence: insight.confidence)
                    Text(insight.message)
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.text)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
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
        .accessibilityHint("Opens the evidence and what to do next")
    }
}

// MARK: - What you've tried

/// Advice the creator marked, most recent first, with its status and date.
struct TriedSection: View {
    let entries: [InsightProgressLog.Entry]
    let onOpen: (CoachInsight) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("What You've Tried")
            RowGroup(entries) { entry in
                InsightRow(insight: entry.insight, detail: entry.dateLine) { onOpen(entry.insight) }
            }
            Text("Kept on this iPhone. Marking records what you did; Growth can't tell whether it changed your numbers.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - What the numbers say

/// Facts and patterns, in the server's order, as quiet rows.
struct NumbersSaySection: View {
    let insights: [CoachInsight]
    let onOpen: (CoachInsight) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("What the Numbers Say")
            RowGroup(insights) { insight in
                InsightRow(insight: insight) { onOpen(insight) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Videos

/// Published videos as rows, newest first or by most views; each opens the
/// Analyst's comparison.
struct GrowthVideosSection: View {
    let videos: [PublishedVideo]
    let message: String?
    @Binding var order: GrowthAdvice.VideoOrder
    let onRetry: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            AdaptiveHStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
                SectionHeader("Published Videos")
                if videos.count > 1 {
                    Menu {
                        Picker("Sort By", selection: $order) {
                            ForEach(GrowthAdvice.VideoOrder.allCases) { Text($0.label).tag($0) }
                        }
                    } label: {
                        Label(order.label, systemImage: "arrow.up.arrow.down")
                            .font(Theme.Font.body)
                            .frame(minHeight: Theme.Size.minTapTarget)
                    }
                    .accessibilityLabel("Sort videos")
                    .accessibilityValue(order.label)
                    .onChange(of: order) { Haptics.selection() }
                }
            }
            if let message {
                InlineErrorBanner(message: "Couldn't load your videos. \(message)", onRetry: onRetry)
            } else if videos.isEmpty {
                Text("Publish a video and its views show here, with the date YouTube reported them. YouTube's numbers are kept for 30 days.")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                RowGroup(videos) { video in
                    NavigationLink(value: video) { PublishedVideoRow(video: video) }
                        .buttonStyle(.plain)
                        .zoomSource(id: video)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct PublishedVideoRow: View {
    let video: PublishedVideo

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(video.title)
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(detail)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the Analyst's read of this video")
    }

    private var detail: String {
        let published = "Published \(video.publishedAt.formatted(date: .abbreviated, time: .omitted))"
        guard let latest = video.latest else { return "\(published) · No views reported yet" }
        return "\(published) · \(latest.viewCount.formatted()) views"
    }
}

#Preview("Growth sections") {
    @Previewable @State var order = GrowthAdvice.VideoOrder.newest
    NavigationStack {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                GrowthLead(dashboard: SampleData.dashboard, isSample: true)
                TryNextSection(
                    advice: GrowthAdvice.tryNext(SampleData.insights), hasInsights: true, hasTried: false,
                    step: { GrowthStep.step(for: $0.id) }, onOpen: { _ in }, onStep: { _ in }
                )
                GrowthVideosSection(videos: SampleData.publishedVideos, message: nil, order: $order, onRetry: {})
                NumbersSaySection(insights: GrowthAdvice.numbersSay(SampleData.insights), onOpen: { _ in })
                GrowthLead(dashboard: nil, isSample: false)
                TryNextSection(advice: [], hasInsights: false, hasTried: false, step: { _ in nil }, onOpen: { _ in }, onStep: { _ in })
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}
