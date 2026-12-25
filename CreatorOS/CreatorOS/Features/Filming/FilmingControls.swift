//
//  FilmingControls.swift
//  CreatorOS
//
//  The pieces around the picture: the top bar (close, timer, countdown,
//  grid and script toggles), the bottom bar (microphone with its level, the
//  record button, the camera switch), the countdown's number, the bar that
//  follows a take (Keep, Check, Retake), and the sharpness hint.
//
//  Every control is clear Liquid Glass (DESIGN.md rule 5: the camera is
//  one of the four places glass is allowed), with a dimming layer so it
//  reads over a bright picture, all in one GlassEffectContainer
//  (FilmingView). Sized for arm's length: 60 pt controls, an 88 pt record
//  button. Under Reduce Transparency they're solid.
//

import AVFoundation
import SwiftUI

// MARK: - Top bar

struct FilmingTopBar: View {
    let isRecording: Bool
    let startedAt: Date?
    let takeNumber: Int
    let hasScript: Bool
    @Binding var countdown: CountdownLength
    @Binding var showsGrid: Bool
    @Binding var showsScript: Bool
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            FilmingIconButton(systemImage: "xmark", label: "Close Filming", action: onClose)
                .disabled(isRecording)
            Spacer(minLength: 0)
            if let startedAt {
                RecordingTimer(startedAt: startedAt)
            } else {
                TakeNumber(number: takeNumber)
            }
            Spacer(minLength: 0)
            CountdownButton(length: $countdown)
                .disabled(isRecording)
            FilmingIconButton(
                systemImage: "grid", label: "Framing grid", isOn: showsGrid
            ) { showsGrid.toggle() }
            FilmingIconButton(
                systemImage: "text.alignleft", label: "Script over the camera", isOn: showsScript
            ) { showsScript.toggle() }
            .disabled(!hasScript)
        }
    }
}

/// "Take 3", on a dark backdrop (text, so not glass).
private struct TakeNumber: View {
    let number: Int
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Text("Take \(number)")
            .font(Theme.Font.mono.weight(.semibold))
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(Theme.Palette.text)
            .padding(.horizontal, Theme.Space.sm)
            .padding(.vertical, Theme.Space.xs)
            .background(Capsule().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
            .accessibilityLabel("Next take: \(number)")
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
                .lineLimit(1)
                .fixedSize()
                .foregroundStyle(Theme.Palette.danger)
                .padding(.horizontal, Theme.Space.sm)
                .padding(.vertical, Theme.Space.xs)
                .background(Capsule().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
                .accessibilityLabel("Recording, \(FilmingModel.formatted(duration: elapsed))")
        }
    }
}

/// Off → 3 → 10: one tap each, the setting shown on the button.
private struct CountdownButton: View {
    @Binding var length: CountdownLength

    var body: some View {
        Button {
            length = length.next
            Haptics.selection()
        } label: {
            Group {
                if length == .off {
                    Image(systemName: "timer")
                        .font(Theme.Font.h2)
                } else {
                    Text(length.shortLabel)
                        .font(Theme.Font.h3.monospacedDigit().weight(.semibold))
                }
            }
            .foregroundStyle(length == .off ? Theme.Palette.text : Theme.Palette.accent)
            .frame(width: Theme.Filming.control, height: Theme.Filming.control)
            .contentShape(Circle())
            .studioGlass(.clear, in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Label(length.accessibilityLabel, systemImage: "timer") }
        .accessibilityLabel(length.accessibilityLabel)
        .accessibilityHint("Changes the countdown before a take: off, 3 or 10 seconds")
    }
}

// MARK: - Bottom bar

struct FilmingBottomBar: View {
    let model: FilmingModel
    let countdown: CountdownLength

    var body: some View {
        HStack(alignment: .center) {
            MicrophoneMenu(model: model)
                .frame(maxWidth: .infinity, alignment: .leading)
            RecordButton(isRecording: model.isRecording, isCounting: model.countdown.isCounting) {
                Task { await model.primaryAction(countdown: countdown) }
            }
            FilmingIconButton(systemImage: "arrow.triangle.2.circlepath.camera", label: switchLabel) {
                Task { await model.switchCamera() }
            }
            .disabled(model.isRecording || model.isSwitchingCamera || model.countdown.isCounting)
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
    let isCounting: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .strokeBorder(Theme.Palette.text, lineWidth: Theme.Filming.recordRing)
                RoundedRectangle(cornerRadius: isRecording ? Theme.Radius.sm : Theme.Filming.recordDotStopped / 2)
                    .fill(Theme.Palette.danger)
                    .frame(
                        width: isRecording ? Theme.Filming.recordDotRecording : Theme.Filming.recordDotStopped,
                        height: isRecording ? Theme.Filming.recordDotRecording : Theme.Filming.recordDotStopped
                    )
            }
            .frame(width: Theme.Filming.recordButton, height: Theme.Filming.recordButton)
            .studioGlass(.clear, in: Circle(), interactive: true)
            // The shape change says "recording" without words.
            .animation(reduceMotion ? nil : Theme.Motion.snappy, value: isRecording)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
        .accessibilityHint("The volume buttons do the same")
    }

    private var label: String {
        if isRecording { return "Stop recording" }
        return isCounting ? "Cancel countdown" : "Start recording"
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
            VStack(spacing: Theme.Space.xs) {
                Image(systemName: model.selectedMicrophone?.kind.systemImage ?? "mic")
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                LevelMeter(level: model.level)
            }
            .frame(width: Theme.Filming.control, height: Theme.Filming.control)
            .contentShape(Circle())
            .studioGlass(.clear, in: Circle(), interactive: true)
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
                    .fill(level > Theme.Filming.loudLevel ? Theme.Palette.danger : Theme.Palette.teal)
                    .frame(width: Theme.Filming.meterWidth * level, height: Theme.Filming.meterHeight)
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Countdown

/// The seconds left, large in the middle of the picture. Tap record (or a
/// volume button) to cancel.
struct CountdownNumber: View {
    let remaining: Int
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        Text("\(remaining)")
            .font(.system(size: Theme.Filming.countdownSize * Theme.Filming.countdownDigitRatio, weight: .bold, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(Theme.Palette.text)
            .contentTransition(.numericText(countsDown: true))
            .frame(width: Theme.Filming.countdownSize, height: Theme.Filming.countdownSize)
            .background(Circle().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
            .accessibilityLabel("Recording in \(remaining)")
            .onChange(of: remaining, initial: true) { _, value in
                AccessibilityNotification.Announcement("\(value)").post()
            }
    }
}

// MARK: - After a take

/// "Take 3 · 2:14" with Keep, Check and Retake, right over the camera.
/// Retake deletes the take, so it asks first.
struct TakeReviewBar: View {
    let take: FilmingTake
    let number: Int
    let onKeep: () -> Void
    let onCheck: () -> Void
    let onRetake: () -> Void

    @State private var isConfirmingRetake = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        VStack(spacing: Theme.Space.sm) {
            Label("Take \(number) saved · \(FilmingModel.formatted(duration: take.duration))", systemImage: "checkmark.circle.fill")
                .font(Theme.Font.body.weight(.medium))
                .foregroundStyle(Theme.Palette.text)
                .padding(.horizontal, Theme.Space.md)
                .padding(.vertical, Theme.Space.xs)
                .background(Capsule().fill(Theme.Filming.backdrop(reduceTransparency: reduceTransparency)))
            HStack(spacing: Theme.Space.sm) {
                ReviewButton(title: "Keep", systemImage: "checkmark", action: onKeep)
                ReviewButton(title: "Check", systemImage: "text.badge.checkmark", action: onCheck)
                ReviewButton(title: "Retake", systemImage: "arrow.counterclockwise") {
                    isConfirmingRetake = true
                }
                .confirmationDialog("Delete take \(number) and record again?", isPresented: $isConfirmingRetake, titleVisibility: .visible) {
                    Button("Delete and Retake", role: .destructive, action: onRetake)
                } message: {
                    Text("This take is removed from this iPhone.")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct ReviewButton: View {
    let title: String
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
                .font(Theme.Font.bodyLarge.weight(.semibold))
                .foregroundStyle(Theme.Palette.text)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity, minHeight: Theme.Filming.control)
                .contentShape(Capsule())
                .studioGlass(.clear, in: Capsule(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Label(title, systemImage: systemImage) }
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
                    .foregroundStyle(Theme.Palette.text)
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

/// A round glass icon button that reads over any picture.
struct FilmingIconButton: View {
    let systemImage: String
    let label: String
    var isOn: Bool?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(Theme.Font.h2)
                .foregroundStyle(isOn == true ? Theme.Palette.accent : Theme.Palette.text)
                .frame(width: Theme.Filming.control, height: Theme.Filming.control)
                .contentShape(Circle())
                .studioGlass(.clear, in: Circle(), interactive: true)
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer { Label(label, systemImage: systemImage) }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn == true ? .isSelected : [])
    }
}

// MARK: - Previews

/// Every control over a bright, busy picture: the hardest case for glass.
private struct FilmingControlsPreview: View {
    @State private var grid = true
    @State private var script = true
    @State private var countdown = CountdownLength.three

    var body: some View {
        StudioGlassContainer {
            VStack(spacing: Theme.Space.lg) {
                FilmingTopBar(
                    isRecording: false, startedAt: nil, takeNumber: 3, hasScript: true,
                    countdown: $countdown, showsGrid: $grid, showsScript: $script, onClose: {}
                )
                CountdownNumber(remaining: 3)
                Spacer()
                TakeReviewBar(take: SampleData.takes[0], number: 2, onKeep: {}, onCheck: {}, onRetake: {})
                FilmingBottomBar(model: FilmingModel(roomID: "r1", library: .device), countdown: countdown)
            }
            .padding(Theme.Space.base)
        }
        .dynamicTypeSize(...Theme.Filming.largestControlText)
        .background {
            // Daylight through a window: white, sky and skin tones.
            LinearGradient(
                colors: [.white, Color(red: 0.75, green: 0.88, blue: 1), Color(red: 0.98, green: 0.85, blue: 0.7)],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }
}

#Preview("Controls, bright picture") {
    FilmingControlsPreview()
        .preferredColorScheme(.dark)
}

#Preview("Controls, Reduce Transparency") {
    FilmingControlsPreview()
        .environment(\.studioSolidGlass, true)
        .preferredColorScheme(.dark)
}
