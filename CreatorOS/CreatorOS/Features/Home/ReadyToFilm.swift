//
//  ReadyToFilm.swift
//  CreatorOS
//
//  How many videos are ready to film against the creator's own target,
//  counted by code (FilmingBuffer). On Home it's one row: the count and
//  the meter. The row opens the full screen: the target, the ready videos,
//  the Producer's one gentle line under target (quiet on a break), and the
//  videos closest to ready. Each video opens its room.
//

import SwiftUI

/// Home's one row.
struct ReadyToFilmRow: View {
    let status: FilmingBuffer.Status

    var body: some View {
        RowGroup([status], id: \.target) { status in
            NavigationLink(value: HomeRoute.buffer) {
                HStack(spacing: Theme.Space.md) {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        Text("Ready to Film")
                            .font(Theme.Font.bodyLarge.weight(.medium))
                            .foregroundStyle(Theme.Palette.text)
                        Text("\(Text("\(status.readyCount)").monospacedDigit()) of \(status.target) ready")
                            .font(Theme.Font.body)
                            .foregroundStyle(status.isBelowTarget ? Theme.Palette.textMuted : Theme.Palette.teal)
                            .numericChange(Double(status.readyCount))
                    }
                    Spacer(minLength: Theme.Space.sm)
                    BufferMeter(ready: status.readyCount, target: status.target)
                        .frame(maxWidth: Theme.Buffer.rowMeterWidth)
                    Image(systemName: "chevron.right")
                        .font(Theme.Font.caption.weight(.semibold))
                        .foregroundStyle(Theme.Palette.textMuted)
                        .accessibilityHidden(true)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Ready to film: \(status.readyCount) of \(status.target) videos")
            .accessibilityHint("Shows your target and the videos closest to ready")
            .accessibilityAddTraits(.isButton)
        }
    }
}

/// The full screen behind the row. It counts for itself, so changing the
/// target here recounts at once.
struct BufferScreen: View {
    let count: (Int) -> FilmingBuffer.Status
    let isOnBreak: Bool

    @AppStorage(FilmingBufferTarget.key) private var target = Theme.Buffer.defaultTarget

    private var status: FilmingBuffer.Status { count(target) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Space.xl) {
                summary
                if !status.ready.isEmpty {
                    VStack(alignment: .leading, spacing: Theme.Space.md) {
                        SectionHeader("Ready")
                        RowGroup(status.ready) { BufferRow(entry: $0, isReady: true) }
                    }
                }
                if status.isBelowTarget {
                    if !isOnBreak, let nudge = FilmingBuffer.nudge(for: status) {
                        ProducerNudge(text: nudge)
                    }
                    if !status.almost.isEmpty {
                        VStack(alignment: .leading, spacing: Theme.Space.md) {
                            SectionHeader("Closest to Ready")
                            RowGroup(Array(status.almost.prefix(Theme.Buffer.almostShown))) { BufferRow(entry: $0, isReady: false) }
                        }
                    }
                }
                Text("Counted from your rooms: a script with every written section marked complete, and a shot list.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Theme.Space.base)
        }
        .background(Theme.Palette.background)
        .navigationTitle("Ready to Film")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Picker("Target", selection: $target) {
                        ForEach(Theme.Buffer.targets, id: \.self) { value in
                            Text(value == 1 ? "1 video" : "\(value) videos").tag(value)
                        }
                    }
                } label: {
                    Label("Target", systemImage: "slider.horizontal.3")
                }
                .accessibilityLabel("Target, \(status.target) videos")
                .accessibilityHint("Choose how many ready-to-film videos you like to have")
            }
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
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
            BufferMeter(ready: status.readyCount, target: status.target)
            if !status.isBelowTarget {
                Label("At your target", systemImage: "checkmark.circle")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.teal)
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
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint("Opens the video's room")
    }
}

#Preview("Ready to film") {
    NavigationStack {
        VStack(spacing: Theme.Space.base) {
            ReadyToFilmRow(status: FilmingBuffer.status(rooms: SampleData.rooms, scripts: SampleData.scripts, target: 3))
            ReadyToFilmRow(status: FilmingBuffer.status(rooms: SampleData.rooms, scripts: SampleData.scripts, target: 1))
            Spacer()
        }
        .padding(Theme.Space.base)
        .background(Theme.Palette.background)
    }
    .preferredColorScheme(.dark)
}

#Preview("Buffer screen") {
    NavigationStack {
        BufferScreen(
            count: { FilmingBuffer.status(rooms: SampleData.rooms, scripts: SampleData.scripts, target: $0) },
            isOnBreak: false
        )
    }
    .preferredColorScheme(.dark)
}
