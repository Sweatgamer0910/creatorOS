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
