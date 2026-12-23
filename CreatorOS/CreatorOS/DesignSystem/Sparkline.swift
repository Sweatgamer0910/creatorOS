//
//  Sparkline.swift
//  CreatorOS
//
//  A tiny trend chart for cards. Product rule: it only ever plots real
//  data (a CoachInsight's trendData, or captured channel snapshots). Never
//  pass it a made-up or placeholder series. With fewer than two points
//  there's no trend, so callers show `Sparkline.isPlottable` first.
//

import Charts
import SwiftUI

struct Sparkline: View {
    let values: [Double]
    /// What VoiceOver says instead of the chart, e.g. from `describe(_:noun:)`.
    let accessibilitySummary: String
    /// A dot on each real capture (DESIGN.md rule 6), where the chart
    /// stands for the channel's numbers rather than decorating a row.
    var showsPoints = false

    static func isPlottable(_ values: [Double]?) -> Bool {
        (values?.count ?? 0) >= 2
    }

    /// Teal only when the trend is up (teal means positive in CreatorOS);
    /// otherwise quiet.
    private var tint: Color { Self.tint(values) }

    /// Shared with channel detail's chart, so both read the same way.
    static func tint(_ values: [Double]) -> Color {
        guard let first = values.first, let last = values.last, last > first else {
            return Theme.Palette.textMuted
        }
        return Theme.Palette.teal
    }

    /// The area under the line: the tint fading to nothing.
    static func areaFill(_ tint: Color) -> LinearGradient {
        LinearGradient(colors: [tint.opacity(Theme.Tint.chartArea), tint.opacity(0)], startPoint: .top, endPoint: .bottom)
    }

    private var floor: Double { values.min() ?? 0 }

    var body: some View {
        Chart {
            ForEach(Array(values.enumerated()), id: \.offset) { index, value in
                AreaMark(
                    x: .value("Point", index),
                    yStart: .value("Low", floor),
                    yEnd: .value("Value", value)
                )
                .foregroundStyle(Self.areaFill(tint))
                .interpolationMethod(.monotone)

                LineMark(x: .value("Point", index), y: .value("Value", value))
                    .foregroundStyle(tint)
                    .lineStyle(StrokeStyle(lineWidth: Theme.Size.sparklineStroke, lineCap: .round))
                    .interpolationMethod(.monotone)

                if showsPoints {
                    PointMark(x: .value("Point", index), y: .value("Value", value))
                        .foregroundStyle(tint)
                        .symbolSize(Theme.Size.sparklinePoint)
                }
            }
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .chartLegend(.hidden)
        .chartYScale(domain: .automatic(includesZero: false))
        .frame(height: Theme.Size.sparklineHeight)
        .accessibilityElement()
        .accessibilityLabel(accessibilitySummary)
    }

    /// "Rising from 120 to 300 over 7 points." Plain words for VoiceOver.
    static func describe(_ values: [Double], noun: String = "points") -> String {
        guard let first = values.first, let last = values.last, values.count >= 2 else {
            return "Not enough data for a trend."
        }
        let from = first.formatted(.number.precision(.fractionLength(0...1)))
        let to = last.formatted(.number.precision(.fractionLength(0...1)))
        let direction = last > first ? "Rising" : last < first ? "Falling" : "Flat"
        if direction == "Flat" {
            return "Flat at \(to) over \(values.count) \(noun)."
        }
        return "\(direction) from \(from) to \(to) over \(values.count) \(noun)."
    }
}

#Preview {
    VStack(spacing: Theme.Space.lg) {
        Sparkline(values: SampleData.insights[1].trendData ?? [], accessibilitySummary: "Rising")
        Sparkline(values: [300, 280, 240, 260, 200], accessibilitySummary: "Falling")
    }
    .cardSurface()
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
