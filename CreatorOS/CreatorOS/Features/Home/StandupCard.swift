//
//  StandupCard.swift
//  CreatorOS
//
//  The Producer's daily standup: due, stuck and drafted, each row opening
//  its room. Rows are counted by code and always show code's facts; the
//  Producer's wording sits alongside, labeled, never in their place.
//

import SwiftUI

struct StandupCard: View {
    let model: StandupModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.base) {
            StandupHeader()
            opening
            switch model.phase {
            case .loading:
                // Rows are counted from the cached Pipeline and rooms.
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text(SkeletonData.longLine).font(Theme.Font.bodyLarge)
                    Text(SkeletonData.shortLine).font(Theme.Font.caption)
                    Text(SkeletonData.line).font(Theme.Font.bodyLarge)
                    Text(SkeletonData.shortLine).font(Theme.Font.caption)
                }
                .foregroundStyle(Theme.Palette.text)
                .skeleton(cachedIn: .contentItem, .room, label: "Loading today's standup")
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            case .loaded:
                if model.rows.isEmpty {
                    quietDay
                } else {
                    ForEach(StandupRow.Section.allCases, id: \.self) { section in
                        let rows = model.rows(in: section)
                        if !rows.isEmpty {
                            StandupSectionView(section: section, rows: rows, model: model)
                        }
                    }
                }
                footnote
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
        .animation(reduceMotion ? nil : Theme.Motion.premiumOut, value: model.phrasing)
    }

    @ViewBuilder
    private var opening: some View {
        if let streaming = model.streamingOpening {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                TeammatePresence(teammate: .producer, activity: "writing today's standup")
                StreamingText(text: streaming)
            }
        } else if let phrasing = model.phrasing, !phrasing.opening.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                StreamingText(text: phrasing.opening, isComplete: true)
                AdaptiveHStack(spacing: Theme.Space.sm) {
                    InsightBadge(kind: phrasing.kind, confidence: phrasing.confidence)
                    if model.usesSampleAnswers {
                        Text("Sample wording")
                            .font(Theme.Font.eyebrow)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var quietDay: some View {
        if model.isOnBreak {
            Text("You're on a break. What's due and what's stuck will be here when you're back; anything the team drafts still shows up.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            quietDayDetail
        }
    }

    private var quietDayDetail: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Nothing due this week, nothing stuck")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text("Give a Pipeline video a due date and it shows up here. A room with no change for \(ProducerStandup.stuckAfterDays) days shows up too, and so does anything the team drafts while you're away.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var footnote: some View {
        Text(model.availability.isReady
             ? "Rows are counted from your Pipeline and rooms. The Producer only words them."
             : "Rows are counted from your Pipeline and rooms. With Apple Intelligence on, the Producer also writes a short summary.")
            .font(Theme.Font.muted)
            .foregroundStyle(Theme.Palette.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct StandupHeader: View {
    var body: some View {
        AdaptiveHStack(spacing: Theme.Space.sm) {
            TeammateGlyph(teammate: .producer)
            VStack(alignment: .leading, spacing: 0) {
                SectionHeader("Today's Standup")
                Text(Teammate.producer.roleName)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Today's standup from the Producer")
    }
}

private struct StandupSectionView: View {
    let section: StandupRow.Section
    let rows: [StandupRow]
    let model: StandupModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Label(section.title, systemImage: section.systemImage)
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityAddTraits(.isHeader)
            ForEach(rows) { row in
                if let destination = row.destination {
                    NavigationLink(value: destination) {
                        StandupRowView(row: row, line: model.line(for: row), opensRoom: true)
                    }
                    .buttonStyle(.plain)
                } else {
                    StandupRowView(row: row, line: model.line(for: row), opensRoom: false)
                }
            }
        }
    }
}

private struct StandupRowView: View {
    let row: StandupRow
    /// The Producer's wording, shown under code's facts.
    let line: String?
    let opensRoom: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.sm) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(row.title)
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.detail)
                    .font(Theme.Font.body)
                    .foregroundStyle(detailColor)
                    .fixedSize(horizontal: false, vertical: true)
                if let line {
                    Text(line)
                        .font(Theme.Font.caption)
                        .foregroundStyle(Teammate.producer.tint)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            if opensRoom {
                Image(systemName: "chevron.right")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
        }
        .padding(.vertical, Theme.Space.xs)
        .frame(minHeight: Theme.Size.minTapTarget)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint(opensRoom ? "Opens the video's room" : "")
    }

    private var detailColor: Color {
        row.isOverdue ? Theme.Palette.danger : Theme.Palette.textMuted
    }
}

#Preview("Standup") {
    @Previewable @State var model = StandupModel(
        api: MockCreatorAPI(latency: .zero),
        engine: MockTeamEngine(wordDelay: .zero),
        defaults: UserDefaults(suiteName: "standup-preview") ?? .standard
    )
    NavigationStack {
        ScrollView {
            StandupCard(model: model)
                .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .task { await model.load() }
    .preferredColorScheme(.dark)
}

#Preview("Standup, no engine") {
    @Previewable @State var model = StandupModel(
        api: MockCreatorAPI(latency: .zero),
        engine: UnavailableTeamEngine(availability: .deviceNotEligible),
        defaults: UserDefaults(suiteName: "standup-preview-no-engine") ?? .standard
    )
    NavigationStack {
        ScrollView {
            StandupCard(model: model)
                .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .task { await model.load() }
    .preferredColorScheme(.dark)
}
