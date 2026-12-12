//
//  DesignGalleryView.swift
//  CreatorOS
//
//  A preview-only screen showing the design system with sample data, so
//  you can see tokens and components in Xcode's canvas while building.
//  Not wired into the running app. The pattern to copy for new screens:
//  one folder per feature under Features/, a View plus (when it loads data)
//  an @Observable model, and a #Preview that uses SampleData.
//

import SwiftUI

struct DesignGalleryView: View {
    var insights: [CoachInsight] = SampleData.insights
    var pipeline: [ContentItem] = SampleData.pipeline

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    VStack(alignment: .leading, spacing: Theme.Space.sm) {
                        Eyebrow(text: "Growth Coach")
                        Text("This week on your channel")
                            .font(Theme.Font.h1)
                            .foregroundStyle(Theme.Palette.text)
                    }

                    ForEach(insights) { insight in
                        VStack(alignment: .leading, spacing: Theme.Space.sm) {
                            InsightBadge(kind: insight.type, confidence: insight.confidence)
                            Text(insight.message)
                                .font(Theme.Font.bodyLarge)
                                .foregroundStyle(Theme.Palette.text)
                        }
                        .cardSurface()
                    }

                    Eyebrow(text: "Pipeline")
                    ForEach(pipeline) { item in
                        HStack {
                            Text(item.title)
                                .font(Theme.Font.h3)
                                .foregroundStyle(Theme.Palette.text)
                            Spacer()
                            Text(item.status.label)
                                .font(Theme.Font.caption)
                                .foregroundStyle(Theme.Palette.textMuted)
                        }
                        .cardSurface(padding: Theme.Space.md, radius: Theme.Radius.md)
                    }

                    TeamGallerySection()
                }
                .padding(Theme.Space.base)
            }
            .background(Theme.Palette.background)
            .navigationTitle("Design Gallery")
        }
    }
}

#Preview {
    DesignGalleryView()
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)
}

/// The team's building blocks (DesignSystem/TeamComponents.swift), with
/// SampleData and the mock engine.
private struct TeamGallerySection: View {
    @State private var contributions = Array(SampleData.contributions.prefix(3))

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            Eyebrow(text: "The team")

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
