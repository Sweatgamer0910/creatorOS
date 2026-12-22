//
//  DesignGalleryView.swift
//  CreatorOS
//
//  A preview-only screen showing the Studio design system (DESIGN.md) with
//  sample data, so tokens and components can be checked in Xcode's canvas
//  at the default text size and at AX5. Not wired into the running app.
//  The pattern to copy for new screens: one folder per feature under
//  Features/, a View plus (when it loads data) an @Observable model, and a
//  #Preview that uses SampleData.
//

import SwiftUI

struct DesignGalleryView: View {
    var insights: [CoachInsight] = SampleData.insights
    var pipeline: [ContentItem] = SampleData.pipeline

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.xl) {
                    TypeGallery()
                    StageTrackGallery()
                    ButtonGallery()
                    InsightGallery(insights: insights)
                    RowGroupGallery(pipeline: pipeline)
                    GlassGallery()
                    EmptyStateView(
                        systemImage: "lightbulb",
                        title: "No ideas yet",
                        message: "Capture the next video before it slips away.",
                        actionTitle: "New Idea",
                        action: {}
                    )
                    TeamGallerySection()
                }
                .padding(Theme.Space.base)
            }
            .background(Theme.Palette.background)
            .navigationTitle("Design Gallery")
        }
    }
}

/// The two voices: SF Pro for the app, New York for the creator's words.
private struct TypeGallery: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Type", actionTitle: "See All") {}
            Text("What should I do next?")
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.text)
            Text("The app speaks in SF Pro.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
            Text("Day 30. One graph. And the reason I almost quit on day 11.")
                .font(Theme.Font.writingLarge)
                .foregroundStyle(Theme.Palette.text)
            Text("I filmed every day for a month. Here is what the numbers said.")
                .font(Theme.Font.writing)
                .foregroundStyle(Theme.Palette.text)
            HStack(alignment: .firstTextBaseline, spacing: Theme.Space.lg) {
                Text("1,240").font(Theme.Font.metric)
                Text("318").font(Theme.Font.metricSmall)
                Text("02:14").font(Theme.Font.mono)
            }
            .foregroundStyle(Theme.Palette.text)
        }
    }
}

private struct StageTrackGallery: View {
    @State private var stage = PipelineStatus.filming

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.base) {
            SectionHeader("Stage Track")
            StageTrack(stage: .scripted, size: .compact)
            StageTrack(stage: stage)
            StageTrack(stage: stage) { stage = $0 }
            StageTrack(stage: .published)
        }
    }
}

/// Each style enabled and disabled, so the off state is plainly off.
private struct ButtonGallery: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Buttons")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { buttons(disabled: false) }
                VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons(disabled: false) }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Space.sm) { buttons(disabled: true) }
                VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons(disabled: true) }
            }
        }
    }

    @ViewBuilder private func buttons(disabled: Bool) -> some View {
        Group {
            Button("Start Script") {}.buttonStyle(.creatorPrimary)
            Button("Edit") {}.buttonStyle(.creatorSecondary)
            Button("Dismiss") {}.buttonStyle(.creatorQuiet)
        }
        .disabled(disabled)
    }
}

private struct InsightGallery: View {
    let insights: [CoachInsight]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Insight Badges")
            ForEach(InsightKind.allCases, id: \.self) { kind in
                InsightBadge(kind: kind, confidence: kind == .hypothesis ? .exploratory : .medium)
            }
            if let insight = insights.first {
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    InsightBadge(kind: insight.type, confidence: insight.confidence)
                    Text(insight.message)
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                }
                .cardSurface()
            }
        }
    }
}

/// One surface for many rows, each with its compact Stage Track.
private struct RowGroupGallery: View {
    let pipeline: [ContentItem]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Pipeline")
            RowGroup(pipeline.prefix(4)) { item in
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text(item.title)
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                    StageTrack(stage: item.status, size: .compact)
                }
            }
        }
    }
}

/// Regular glass for controls; clear glass only over the camera (a
/// stand-in picture here). Solid surfaces under Reduce Transparency and
/// before iOS 26.
private struct GlassGallery: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Glass")
            Label("Tighten", systemImage: "scissors")
                .padding(Theme.Space.md)
                .studioGlass(in: Capsule(), interactive: true)
            ZStack {
                LinearGradient(
                    colors: [Theme.Palette.Team.researcher, Theme.Palette.Team.packager],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                Label("Over the camera", systemImage: "camera")
                    .padding(Theme.Space.md)
                    .studioGlass(.clear, in: Capsule())
            }
            .frame(height: Theme.Size.captureChartHeight)
            .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.lg, style: .continuous))
            .accessibilityElement(children: .combine)
        }
        .foregroundStyle(Theme.Palette.text)
    }
}

#Preview("Default size") {
    DesignGalleryView()
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)
}

#Preview("AX5") {
    DesignGalleryView()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)
}

/// The team's building blocks (DesignSystem/TeamComponents.swift), with
/// SampleData and the mock engine.
private struct TeamGallerySection: View {
    @State private var contributions = Array(SampleData.contributions.prefix(3))

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            SectionHeader("The Team")

            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                TeammatePresence(teammate: .writer, target: .script(.hook))
                TeammatePresence(teammate: .packager, activity: "trying titles")
            }

            StreamingText(
                text: "Day 30. One graph. And the reason I almost quit on day 11.",
                isComplete: true
            )
            .cardSurface()

            // Accept, Edit and Dismiss work here, so the outcome states and
            // their haptics can be tried in the canvas.
            ForEach($contributions) { $contribution in
                ContributionCard(
                    contribution: contribution,
                    isSample: true,
                    onAccept: { contribution.status = .accepted },
                    onEdit: { contribution.status = .edited },
                    onDismiss: { contribution.status = .dismissed }
                )
            }

            TeamUnavailableView(availability: .appleIntelligenceOff)
        }
    }
}
