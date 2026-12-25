//
//  ReadyToFilmWidgetView.swift
//  CreatorOSWidget
//
//  The circular Lock Screen widget: videos ready to film against the
//  creator's target (FilmingBuffer, the same count as Home's row). Tapping
//  opens Home.
//

import SwiftUI
import WidgetKit

struct ReadyToFilmWidgetView: View {
    let entry: CreatorEntry

    var body: some View {
        ZStack {
            AccessoryWidgetBackground()
            switch entry.state {
            case .ready(let snapshot):
                ReadyGauge(ready: snapshot.ready)
            case .unavailable, .waitingForApp:
                Image(systemName: "video")
                    .font(Theme.Font.h3)
                    .accessibilityLabel("Ready to film: open CreatorOS to load")
            }
        }
        .widgetURL(WidgetLink.url(.home))
        .previewingWithoutColor(entry.previewsWithoutColor)
    }
}

private struct ReadyGauge: View {
    let ready: WidgetSnapshot.Ready

    var body: some View {
        // Past the target the ring is simply full; the number says how many.
        Gauge(value: Double(min(ready.count, ready.target)), in: 0...Double(max(ready.target, 1))) {
            Image(systemName: "video.fill")
        } currentValueLabel: {
            Text("\(ready.count)")
                .monospacedDigit()
        } minimumValueLabel: {
            Text("0")
        } maximumValueLabel: {
            Text("\(ready.target)")
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Ready to film: \(ready.count) of \(ready.target) videos")
    }
}
