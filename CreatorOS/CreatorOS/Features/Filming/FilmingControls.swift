//
//  FilmingControls.swift
//  CreatorOS
//
//  The pieces around the picture: the top bar (close, timer, grid and
//  script toggles), the bottom bar (microphone with its level, the record
//  button, the camera switch), and the sharpness hint.
//

import AVFoundation
import SwiftUI

// MARK: - Top bar

struct FilmingTopBar: View {
    let isRecording: Bool
    let startedAt: Date?
    let takeNumber: Int
    let hasScript: Bool
    @Binding var showsGrid: Bool
    @Binding var showsScript: Bool
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            FilmingIconButton(systemImage: "xmark", label: "Close Filming", action: onClose)
                .disabled(isRecording)
            Spacer()
            if let startedAt {
                RecordingTimer(startedAt: startedAt)
            } else {
                Text("Take \(takeNumber)")
                    .font(Theme.Font.mono)
                    .foregroundStyle(Theme.Palette.text)
                    .accessibilityLabel("Next take: \(takeNumber)")
            }
            Spacer()
            FilmingIconButton(
                systemImage: "grid", label: "Framing grid", isOn: showsGrid
            ) { showsGrid.toggle() }
            FilmingIconButton(
                systemImage: "text.alignleft", label: "Script over the camera", isOn: showsScript
            ) { showsScript.toggle() }
            .disabled(!hasScript)
        }
        .sensoryFeedback(.selection, trigger: showsGrid)
        .sensoryFeedback(.selection, trigger: showsScript)
    }
}

/// Time since the take started, in red mono like a camera.
private struct RecordingTimer: View {
    let startedAt: Date
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let elapsed = max(0, context.date.timeIntervalSince(startedAt))
            Label(FilmingModel.formatted(duration: elapsed), systemImage: "record.circle")
                .font(Theme.Font.mono.weight(.semibold))
                .foregroundStyle(Theme.Palette.danger)
                .padding(.horizontal, Theme.Space.sm)
                .padding(.vertical, Theme.Space.xs)
                .background(Capsule().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
                .accessibilityLabel("Recording, \(FilmingModel.formatted(duration: elapsed))")
        }
    }
}

// MARK: - Bottom bar

struct FilmingBottomBar: View {
    let model: FilmingModel

    var body: some View {
        HStack(alignment: .center) {
            MicrophoneMenu(model: model)
                .frame(maxWidth: .infinity, alignment: .leading)
            RecordButton(isRecording: model.isRecording) {
                Task { await model.toggleRecording() }
            }
            FilmingIconButton(systemImage: "arrow.triangle.2.circlepath.camera", label: switchLabel) {
                Task { await model.switchCamera() }
            }
            .disabled(model.isRecording || model.isSwitchingCamera)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var switchLabel: String {
        model.position == .front ? "Switch to the back camera" : "Switch to the front camera"
    }
}

/// The one primary action on this screen: start or stop the take.
private struct RecordButton: View {
    let isRecording: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(Theme.Palette.text, lineWidth: Theme.Filming.recordRing)
                    .frame(width: Theme.Filming.recordButton, height: Theme.Filming.recordButton)
                RoundedRectangle(cornerRadius: isRecording ? Theme.Radius.sm : Theme.Filming.recordDotStopped / 2)
                    .fill(Theme.Palette.danger)
                    .frame(
                        width: isRecording ? Theme.Filming.recordDotRecording : Theme.Filming.recordDotStopped,
                        height: isRecording ? Theme.Filming.recordDotRecording : Theme.Filming.recordDotStopped
                    )
            }
            // The shape change says "recording" without words.
            .animation(reduceMotion ? nil : Theme.Motion.snappy, value: isRecording)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(isRecording ? "Stop recording" : "Start recording")
        .accessibilityHint("The volume buttons do the same")
    }
}

/// Which microphone records, with its live level.
private struct MicrophoneMenu: View {
    let model: FilmingModel

    var body: some View {
        Menu {
            Section("Record with") {
                ForEach(model.microphones) { microphone in
                    Button {
                        Task { await model.selectMicrophone(microphone) }
                    } label: {
                        if microphone.id == model.microphoneID {
                            Label(microphone.name, systemImage: "checkmark")
                        } else {
                            Label(microphone.name, systemImage: microphone.kind.systemImage)
                        }
                    }
                }
            }
            if model.microphones.contains(where: { $0.kind == .bluetooth }) {
                Text("Bluetooth mics record at call quality. A wired or USB-C mic sounds better.")
            }
        } label: {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Label(
                    model.selectedMicrophone?.name ?? "Microphone",
                    systemImage: model.selectedMicrophone?.kind.systemImage ?? "mic"
                )
                .font(Theme.Font.caption.weight(.medium))
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(1)
                LevelMeter(level: model.level)
            }
            .frame(minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityLabel("Microphone: \(model.selectedMicrophone?.name ?? "default")")
        .accessibilityValue("Level \(Int(model.level * 100)) percent")
        .accessibilityHint("Choose the built-in, wired, Bluetooth or USB-C microphone")
    }
}

/// A live input level: teal while healthy, amber near the top.
struct LevelMeter: View {
    let level: Double

    var body: some View {
        Capsule()
            .fill(Theme.Palette.border)
            .frame(width: Theme.Filming.meterWidth, height: Theme.Filming.meterHeight)
            .overlay(alignment: .leading) {
                Capsule()
                    .fill(level > 0.85 ? Theme.Palette.accent : Theme.Palette.teal)
                    .frame(width: Theme.Filming.meterWidth * level, height: Theme.Filming.meterHeight)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Sharpness hint

/// Shown before recording when a quick Vision check thinks the picture is
/// soft. Labeled as a hypothesis: it's a hint, not a measurement.
struct SharpnessHintCard: View {
    let hint: FilmingModel.SharpnessHint

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            HStack(spacing: Theme.Space.sm) {
                Image(systemName: hint == .smudged ? "drop.circle" : "camera.metering.unknown")
                    .foregroundStyle(Theme.Palette.accent)
                    .accessibilityHidden(true)
                Text(hint.title)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            InsightBadge(kind: .hypothesis, confidence: .exploratory)
            Text(hint.message)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Text("Hint only. You can still record.")
                .font(Theme.Font.muted)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .cardSurface()
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Shared

/// A round icon button that reads over any picture.
struct FilmingIconButton: View {
    let systemImage: String
    let label: String
    var isOn: Bool?
    let action: () -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Font.h3)
                .foregroundStyle(isOn == true ? Theme.Palette.accent : Theme.Palette.text)
                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                .background(Circle().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
        }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn == true ? .isSelected : [])
    }
}

#Preview("Controls") {
    @Previewable @State var grid = true
    @Previewable @State var script = true
    VStack(spacing: Theme.Space.xl) {
        FilmingTopBar(
            isRecording: false, startedAt: nil, takeNumber: 3, hasScript: true,
            showsGrid: $grid, showsScript: $script, onClose: {}
        )
        SharpnessHintCard(hint: .soft)
        FilmingBottomBar(model: FilmingModel(roomID: "r1", library: .device))
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.surfaceRaised)
    .preferredColorScheme(.dark)
}
