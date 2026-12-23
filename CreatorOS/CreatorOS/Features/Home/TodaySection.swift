//
//  TodaySection.swift
//  CreatorOS
//
//  The Producer's daily standup on Home: the Producer's sentence with its
//  badge, then at most three rows in one group (due, stuck, drafted, each
//  opening its room) and Show All for the rest. Rows are counted by code
//  (ProducerStandup) and always show code's facts; the Producer's wording
//  sits alongside, labeled, never in their place. How they're counted is
//  behind the info button.
//

import SwiftUI

struct TodaySection: View {
    let model: StandupModel
    let onShowAll: () -> Void

    /// Rows shown on Home before Show All.
    static let shownRows = 3

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            TodayHeader(
                availability: model.availability,
                showAll: model.rows.count > Self.shownRows ? onShowAll : nil
            )
            ProducerOpening(model: model)
            switch model.phase {
            case .loading:
                // Rows are counted from the cached Pipeline and rooms.
                RowGroup(Array(SkeletonData.ideas.prefix(2))) { idea in
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text(idea.title).font(Theme.Font.bodyLarge)
                        Text(SkeletonData.shortLine).font(Theme.Font.body)
                    }
                    .foregroundStyle(Theme.Palette.text)
                }
                .skeleton(cachedIn: .contentItem, .room, label: "Loading today's standup")
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            case .loaded:
                if model.rows.isEmpty {
                    QuietDay(isOnBreak: model.isOnBreak)
                } else {
                    StandupRows(rows: Array(model.rows.prefix(Self.shownRows)), model: model)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(reduceMotion ? nil : Theme.Motion.premiumOut, value: model.phrasing)
    }
}

/// "Today", the info button that explains the counting, and Show All.
private struct TodayHeader: View {
    let availability: TeamAvailability
    let showAll: (() -> Void)?

    @State private var isExplaining = false

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.xs) {
            Text("Today")
                .font(Theme.Font.section)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Button {
                isExplaining = true
            } label: {
                Image(systemName: "info.circle")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("How Today is counted")
            .popover(isPresented: $isExplaining) {
                CountingNote(availability: availability)
                    .presentationCompactAdaptation(.popover)
            }
            Spacer(minLength: 0)
            if let showAll {
                Button("Show All", action: showAll)
                    .buttonStyle(.creatorQuiet)
                    .fixedSize()
                    .accessibilityLabel("Show all of today's standup")
            }
        }
    }
}

/// What's counted, and who words it.
private struct CountingNote: View {
    let availability: TeamAvailability

    var body: some View {
        Text(text)
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(idealWidth: Theme.Size.readableText, alignment: .leading)
            .padding(Theme.Space.base)
    }

    private var text: String {
        let rows = "Rows are counted from your Pipeline and rooms: videos overdue or due in the next \(ProducerSchedule.lookAheadDays) days, rooms with no change for \(ProducerStandup.stuckAfterDays) days, and anything the team drafted since your last visit."
        return availability.isReady
            ? "\(rows) The Producer only words them."
            : "\(rows) With Apple Intelligence on, the Producer also writes a short summary."
    }
}

/// The Producer's sentence, streaming in, then settled with its badge.
struct ProducerOpening: View {
    let model: StandupModel

    var body: some View {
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
                            .font(Theme.Font.muted)
                            .foregroundStyle(Theme.Palette.textMuted)
                    }
                }
            }
        }
    }
}

private struct QuietDay: View {
    let isOnBreak: Bool

    var body: some View {
        Text(isOnBreak
             ? "You're on a break. What's due and what's stuck will be here when you're back."
             : "Nothing due this week, nothing stuck.")
            .font(Theme.Font.body)
            .foregroundStyle(Theme.Palette.textMuted)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Standup rows in one group, each opening its room.
struct StandupRows: View {
    let rows: [StandupRow]
    let model: StandupModel

    var body: some View {
        RowGroup(rows) { row in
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

private struct StandupRowView: View {
    let row: StandupRow
    /// The Producer's wording, shown under code's facts.
    let line: String?
    let opensRoom: Bool

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Space.md) {
            Image(systemName: row.section.systemImage)
                .font(Theme.Font.body)
                .foregroundStyle(row.isOverdue ? Theme.Palette.danger : Theme.Palette.textMuted)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(row.title)
                    .font(Theme.Font.bodyLarge.weight(.medium))
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                Text(row.detail)
                    .font(Theme.Font.body)
                    .foregroundStyle(row.isOverdue ? Theme.Palette.danger : Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
                if let line {
                    Text(line)
                        .font(Theme.Font.body)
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
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(row.section.title): \(row.title). \(row.detail)\(line.map { ". The Producer: \($0)" } ?? "")")
        .accessibilityHint(opensRoom ? "Opens the video's room" : "")
    }
}

// MARK: - Show All

/// Every standup row, by section.
struct StandupScreen: View {
    let model: StandupModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                ProducerOpening(model: model)
                ForEach(StandupRow.Section.allCases, id: \.self) { section in
                    let rows = model.rows(in: section)
                    if !rows.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.Space.md) {
                            SectionHeader(section.title)
                            StandupRows(rows: rows, model: model)
                        }
                    }
                }
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .navigationTitle("Today")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview("Today") {
    @Previewable @State var model = StandupModel(
        api: MockCreatorAPI(latency: .zero),
        engine: MockTeamEngine(wordDelay: .zero),
        defaults: UserDefaults(suiteName: "standup-preview") ?? .standard
    )
    NavigationStack {
        ScrollView {
            TodaySection(model: model, onShowAll: {})
                .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .task { await model.load() }
    .preferredColorScheme(.dark)
}

#Preview("Today, no engine") {
    @Previewable @State var model = StandupModel(
        api: MockCreatorAPI(latency: .zero),
        engine: UnavailableTeamEngine(availability: .deviceNotEligible),
        defaults: UserDefaults(suiteName: "standup-preview-no-engine") ?? .standard
    )
    NavigationStack {
        StandupScreen(model: model)
    }
    .task { await model.load() }
    .preferredColorScheme(.dark)
}
