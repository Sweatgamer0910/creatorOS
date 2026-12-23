//
//  ReadyToFilmCard.swift
//  CreatorOS
//
//  How many videos are ready to film against the creator's own target,
//  counted by code (FilmingBuffer). Under target, the Producer adds one
//  gentle line about the closest video; on a break it stays quiet. Each
//  video opens its room.
//

import SwiftUI

struct ReadyToFilmCard: View {
    let status: FilmingBuffer.Status
    @Binding var target: Int
    let isOnBreak: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            header
            count
            BufferMeter(ready: status.readyCount, target: status.target)
            if !status.ready.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(status.ready) { entry in
                        BufferRow(entry: entry, isReady: true)
                    }
                }
            }
            if status.isBelowTarget {
                if !isOnBreak, let nudge = FilmingBuffer.nudge(for: status) {
                    ProducerNudge(text: nudge)
                }
                if !status.almost.isEmpty {
                    closest
                }
            } else {
                Label("At your target", systemImage: "checkmark.circle")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.teal)
            }
            Text("Counted from your rooms: a script with every written section marked complete, and a shot list.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    private var header: some View {
        HStack {
            SectionHeader("Ready to Film")
            Spacer()
            Menu {
                Picker("Target", selection: $target) {
                    ForEach(Theme.Buffer.targets, id: \.self) { value in
                        Text(value == 1 ? "1 video" : "\(value) videos").tag(value)
                    }
                }
            } label: {
                Label("Target \(status.target)", systemImage: "slider.horizontal.3")
                    .font(Theme.Font.caption.weight(.medium))
                    .frame(minHeight: Theme.Size.minTapTarget)
            }
            .accessibilityLabel("Target, \(status.target) videos")
            .accessibilityHint("Choose how many ready-to-film videos you like to have")
        }
    }

    private var count: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.sm) {
            Text("\(status.readyCount)")
                .font(Theme.Font.display.monospacedDigit())
                .foregroundStyle(Theme.Palette.text)
                .numericChange(Double(status.readyCount))
            Text("of \(status.target) ready")
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(status.readyCount) of \(status.target) videos ready to film")
    }

    private var closest: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Closest to ready")
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityAddTraits(.isHeader)
            ForEach(status.almost.prefix(Theme.Buffer.almostShown)) { entry in
                BufferRow(entry: entry, isReady: false)
            }
        }
    }
}

/// One slot per targeted video: filled for each one that's ready.
private struct BufferMeter: View {
    let ready: Int
    let target: Int

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            ForEach(0..<target, id: \.self) { slot in
                Capsule()
                    .fill(slot < ready ? Theme.Palette.teal : Theme.Palette.border)
                    .frame(height: Theme.Buffer.slotHeight)
            }
        }
        .accessibilityHidden(true)
    }
}

/// The Producer's one line, labeled: a suggestion, not a fact.
private struct ProducerNudge: View {
    let text: String

    var body: some View {
        AdaptiveHStack(alignment: .top, spacing: Theme.Space.sm) {
            TeammateGlyph(teammate: .producer)
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text(text)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                InsightBadge(kind: .recommendation, confidence: .medium)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("The Producer: \(text)")
    }
}

private struct BufferRow: View {
    let entry: FilmingBuffer.Entry
    let isReady: Bool

    var body: some View {
        NavigationLink(value: entry.destination) {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: isReady ? "checkmark.circle.fill" : "circle.dashed")
                    .foregroundStyle(isReady ? Theme.Palette.teal : Theme.Palette.textMuted)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(entry.title)
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    if !isReady {
                        Text(entry.needs)
                            .font(Theme.Font.caption)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Theme.Size.minTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the video's room")
    }
}

#Preview("Ready to film") {
    @Previewable @State var target = 3
    NavigationStack {
        ScrollView {
            VStack(spacing: Theme.Space.base) {
                ReadyToFilmCard(
                    status: FilmingBuffer.status(rooms: SampleData.rooms, scripts: SampleData.scripts, target: target),
                    target: $target, isOnBreak: false
                )
                ReadyToFilmCard(
                    status: FilmingBuffer.status(rooms: SampleData.rooms, scripts: SampleData.scripts, target: 1),
                    target: .constant(1), isOnBreak: false
                )
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}
