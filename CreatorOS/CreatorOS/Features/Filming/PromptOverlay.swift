//
//  PromptOverlay.swift
//  CreatorOS
//
//  The script over the camera: a translucent band at the top of the screen,
//  right under the front camera, so reading keeps the creator's eyes near
//  the lens. It scrolls while a take records (and on a tap), at the same
//  speed as the full-screen Teleprompter. Drag to move back or forward.
//

import SwiftUI

struct PromptOverlay: View {
    let script: Script
    let isRecording: Bool

    @AppStorage("teleprompter.speed") private var speed = Theme.Teleprompter.defaultSpeed
    @AppStorage("filming.promptFontSize") private var fontSize = Theme.Filming.defaultPromptFontSize
    @State private var model = TeleprompterModel()
    @State private var contentHeight: Double = 0
    @State private var lastDragHeight: Double = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .bottomTrailing) {
                TimelineView(.animation(paused: !model.isPlaying)) { context in
                    let offset = min(model.offset(at: context.date, speed: speed), contentHeight)
                    TeleprompterText(sections: script.readableSections, fontSize: fontSize)
                        .onGeometryChange(for: Double.self, of: { $0.size.height }) { contentHeight = $0 }
                        .padding(.top, Theme.Space.base)
                        .offset(y: -offset)
                        .onChange(of: contentHeight > 0 && offset >= contentHeight) { _, reachedEnd in
                            if reachedEnd && model.isPlaying {
                                model.pause(speed: speed, limit: contentHeight)
                            }
                        }
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                .clipped()
                .mask(fadeEdges)
                .contentShape(Rectangle())
                .onTapGesture(perform: togglePlayback)
                .gesture(scrubGesture)
                .accessibilityAction(named: model.isPlaying ? "Pause script" : "Scroll script", togglePlayback)

                sizeButtons
            }
        }
        .background(Theme.Filming.backdrop(reduceTransparency: reduceTransparency))
        .onChange(of: isRecording) { _, recording in
            // Recording starts the script; stopping holds its place.
            if recording {
                model.play()
            } else {
                model.pause(speed: speed, limit: contentHeight)
            }
        }
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.isPlaying)
    }

    /// Text fades in and out at the band's edges instead of being cut.
    private var fadeEdges: some View {
        LinearGradient(
            stops: [
                .init(color: .clear, location: 0),
                .init(color: .black, location: 0.12),
                .init(color: .black, location: 0.85),
                .init(color: .clear, location: 1),
            ],
            startPoint: .top, endPoint: .bottom
        )
    }

    private var sizeButtons: some View {
        HStack(spacing: Theme.Space.xs) {
            sizeButton("textformat.size.smaller", label: "Smaller script text", step: -Theme.Teleprompter.fontStep)
            sizeButton("textformat.size.larger", label: "Larger script text", step: Theme.Teleprompter.fontStep)
        }
        .padding(Theme.Space.xs)
    }

    private func sizeButton(_ systemImage: String, label: String, step: Double) -> some View {
        Button {
            let range = Theme.Filming.promptFontSizes
            fontSize = min(max(fontSize + step, range.lowerBound), range.upperBound)
        } label: {
            Image(systemName: systemImage)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityLabel(label)
    }

    private var scrubGesture: some Gesture {
        DragGesture(minimumDistance: Theme.Space.sm)
            .onChanged { value in
                let delta = value.translation.height - lastDragHeight
                lastDragHeight = value.translation.height
                model.scrub(by: -delta, speed: speed, limit: contentHeight)
            }
            .onEnded { _ in lastDragHeight = 0 }
    }

    private func togglePlayback() {
        if model.isPlaying {
            model.pause(speed: speed, limit: contentHeight)
        } else {
            if contentHeight > 0 && model.offset(at: .now, speed: speed) >= contentHeight {
                model.restart()
            }
            model.play()
        }
    }
}

#Preview("Script over the camera") {
    ZStack(alignment: .top) {
        Theme.Palette.surfaceRaised.ignoresSafeArea()
        PromptOverlay(script: SampleData.scripts[0], isRecording: false)
            .containerRelativeFrame(.vertical) { height, _ in height * Theme.Filming.promptHeight }
    }
    .preferredColorScheme(.dark)
}
