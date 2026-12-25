//
//  ChannelChart.swift
//  CreatorOS
//
//  Channel detail's chart: the sparkline's line, colors and shape at full
//  size, with a point on every real capture, y-axis labels, a few dates,
//  and no line drawn across a gap of more than two days. Scrubbing snaps a
//  rule and marker to the nearest capture with a selection haptic per
//  point. Publish days sit along the bottom; tapping one lists what was
//  published that day. Audio graphs and VoiceOver read every point.
//

import Charts
import SwiftUI

struct ChannelChart: View {
    let points: [ChannelSeries.Point]
    let metric: ChannelSeries.Metric
    let window: ClosedRange<Date>
    let publishDays: [ChannelSeries.PublishDay]
    /// The capture under the finger; nil when not scrubbing.
    @Binding var scrubbed: ChannelSeries.Point?
    let onOpenVideo: (PublishedVideo) -> Void

    @State private var selectedDate: Date?
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var openDay: ChannelSeries.PublishDay?

    private var values: [Double] { points.map { Double($0.value) } }
    private var tint: Color { Sparkline.tint(values) }
    private var low: Double { values.min() ?? 0 }
    private var hasGaps: Bool { (points.last?.segment ?? 0) > 0 }

    /// Room below the lowest capture for the publish marks, as a share of
    /// the data's span, so a mark never sits on the line.
    private static let markLane = 0.3
    private static let headroom = 0.05

    /// Days between date labels: about four across, two at accessibility
    /// sizes, so they never overlap.
    private var dateStride: Int {
        let days = ChannelSeries.dayCount(from: window.lowerBound, to: window.upperBound)
        return max(1, Int((Double(days) / (dynamicTypeSize.isAccessibilitySize ? 2 : 4)).rounded(.up)))
    }

    private var yDomain: ClosedRange<Double> {
        let high = values.max() ?? 1
        let span = max(high - low, 1)
        return (low - span * Self.markLane)...(high + span * Self.headroom)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            chart
            if let openDay {
                PublishDayDetail(day: openDay, onOpen: onOpenVideo)
            }
            Text(caption)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: points) {
            scrubbed = nil
            openDay = nil
        }
    }

    private var caption: String {
        var parts = ["Each dot is one capture from YouTube."]
        if hasGaps { parts.append("The line breaks where days have no capture.") }
        if !publishDays.isEmpty { parts.append("Tap a video mark to see what was published that day.") }
        return parts.joined(separator: " ")
    }

    private var chart: some View {
        styled(plot)
            .accessibilityChartDescriptor(ChannelChartDescriptor(points: points, metric: metric))
            .accessibilityLabel(ChannelSeries.summary(points, metric: metric))
            .chartXSelection(value: $selectedDate)
            // After the chart's label, so each mark keeps its own.
            .chartOverlay { proxy in publishMarks(proxy) }
            .frame(height: Theme.Size.channelChartHeight)
            .onChange(of: selectedDate) { _, date in snap(to: date) }
    }

    private var plot: some View {
        Chart {
            ForEach(points) { point in
                captureMarks(point)
            }
            if let scrubbed {
                selectionMarks(scrubbed)
            }
        }
    }

    /// The sparkline's area, line and dot for one capture. `series` keeps
    /// each run of captures separate, so no line crosses a long gap.
    @ChartContentBuilder
    private func captureMarks(_ point: ChannelSeries.Point) -> some ChartContent {
        AreaMark(
            x: .value("Date", point.date),
            yStart: .value("Low", low),
            yEnd: .value(metric.label, Double(point.value)),
            series: .value("Run", point.segment)
        )
        .foregroundStyle(Sparkline.areaFill(tint))
        .interpolationMethod(.monotone)
        .accessibilityHidden(true)

        LineMark(
            x: .value("Date", point.date),
            y: .value(metric.label, Double(point.value)),
            series: .value("Run", point.segment)
        )
        .foregroundStyle(tint)
        .lineStyle(StrokeStyle(lineWidth: Theme.Size.sparklineStroke, lineCap: .round))
        .interpolationMethod(.monotone)
        .accessibilityHidden(true)

        PointMark(x: .value("Date", point.date), y: .value(metric.label, Double(point.value)))
            .foregroundStyle(tint)
            .symbolSize(Theme.Size.sparklinePoint)
            .accessibilityLabel(point.date.formatted(date: .abbreviated, time: .omitted))
            .accessibilityValue("\(point.value.formatted()) \(metric.label.lowercased())")
    }

    @ChartContentBuilder
    private func selectionMarks(_ point: ChannelSeries.Point) -> some ChartContent {
        RuleMark(x: .value("Date", point.date))
            .foregroundStyle(Theme.Palette.border)
            .accessibilityHidden(true)
        PointMark(x: .value("Date", point.date), y: .value(metric.label, Double(point.value)))
            .foregroundStyle(tint)
            .symbolSize(Theme.Size.chartSelectedPoint)
            .accessibilityHidden(true)
    }

    private func styled(_ chart: some View) -> some View {
        chart
            .chartXScale(domain: window)
            .chartYScale(domain: yDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .day, count: dateStride)) { _ in
                    AxisGridLine().foregroundStyle(Theme.Palette.border)
                    AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                }
            }
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: dynamicTypeSize.isAccessibilitySize ? 3 : 4)) { value in
                    AxisGridLine().foregroundStyle(Theme.Palette.border)
                    AxisValueLabel {
                        if let number = value.as(Double.self) {
                            Text(number.formatted(.number.notation(.compactName)))
                        }
                    }
                }
            }
            .chartLegend(.hidden)
    }

    /// Snaps to the nearest real capture, with one haptic per point.
    private func snap(to date: Date?) {
        let next = date.flatMap { ChannelSeries.nearest(to: $0, in: points) }
        guard next != scrubbed else { return }
        scrubbed = next
        if next != nil { Haptics.selection() }
    }

    /// A mark on each publish day, along the bottom of the plot.
    private func publishMarks(_ proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            if let anchor = proxy.plotFrame {
                let frame = geometry[anchor]
                ForEach(publishDays) { day in
                    if let x = proxy.position(forX: midday(day.day)) {
                        Button {
                            Haptics.selection()
                            openDay = openDay == day ? nil : day
                        } label: {
                            Image(systemName: "play.rectangle.fill")
                                .font(Theme.Font.caption)
                                .dynamicTypeSize(...Theme.Size.largestChartMark)
                                .foregroundStyle(openDay == day ? Theme.Palette.text : Theme.Palette.textMuted)
                                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityShowsLargeContentViewer {
                            Label("Published", systemImage: "play.rectangle.fill")
                        }
                        .position(x: frame.minX + x, y: frame.maxY - Theme.Size.minTapTarget / 2)
                        .accessibilityLabel("Published on \(day.day.formatted(.dateTime.month(.wide).day()))")
                        .accessibilityValue(day.videos.map(\.title).joined(separator: ", "))
                        .accessibilityHint("Shows the videos published that day")
                        .accessibilityAddTraits(openDay == day ? .isSelected : [])
                    }
                }
            }
        }
    }

    private func midday(_ day: Date) -> Date {
        Calendar.current.date(byAdding: .hour, value: 12, to: day) ?? day
    }
}

// MARK: - Publish day

/// What was published on the tapped day; each video opens its read.
/// Only "published on this day": it never says the video moved the line.
private struct PublishDayDetail: View {
    let day: ChannelSeries.PublishDay
    let onOpen: (PublishedVideo) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Published on this day, \(day.day.formatted(.dateTime.month(.wide).day()))")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
            RowGroup(day.videos) { video in
                Button { onOpen(video) } label: {
                    HStack(spacing: Theme.Space.sm) {
                        Image(systemName: "play.rectangle.fill")
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                        Text(video.title)
                            .font(Theme.Font.bodyLarge.weight(.medium))
                            .foregroundStyle(Theme.Palette.text)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(Theme.Font.caption.weight(.semibold))
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the Analyst's read of this video")
            }
        }
    }
}

// MARK: - Audio graph

/// The same captures for Audio Graphs: date across, the metric up.
struct ChannelChartDescriptor: AXChartDescriptorRepresentable {
    let points: [ChannelSeries.Point]
    let metric: ChannelSeries.Metric

    func makeChartDescriptor() -> AXChartDescriptor {
        let times = points.map { $0.date.timeIntervalSince1970 }
        let values = points.map { Double($0.value) }
        let firstTime = times.min() ?? 0
        let lowest = values.min() ?? 0
        let xAxis = AXNumericDataAxisDescriptor(
            title: "Date",
            range: firstTime...max(times.max() ?? firstTime, firstTime + 1),
            gridlinePositions: []
        ) { Date(timeIntervalSince1970: $0).formatted(date: .abbreviated, time: .omitted) }
        let yAxis = AXNumericDataAxisDescriptor(
            title: metric.label,
            range: lowest...max(values.max() ?? lowest, lowest + 1),
            gridlinePositions: []
        ) { Int($0).formatted() }
        let series = AXDataSeriesDescriptor(
            name: metric.label,
            isContinuous: true,
            dataPoints: zip(times, values).map { AXDataPoint(x: $0, y: $1) }
        )
        return AXChartDescriptor(
            title: "\(metric.label) by day",
            summary: ChannelSeries.summary(points, metric: metric),
            xAxis: xAxis,
            yAxis: yAxis,
            additionalAxes: [],
            series: [series]
        )
    }
}

// MARK: - Preview data

/// Previews only: a month of captures with two gaps, and a single capture.
enum ChannelDetailPreviewData {
    static let month: DashboardSnapshot = {
        let missing: Set<Int> = [9, 10, 11, 12, 20]
        let history = (0..<30).filter { !missing.contains($0) }.map { day in
            ChannelSnapshot(
                capturedAt: Calendar.current.date(byAdding: .day, value: day - 29, to: .now) ?? .now,
                subscriberCount: 1_100 + day * 5 - (day > 22 ? (day - 22) * 3 : 0),
                viewCount: 38_000 + day * 320 + (day % 4) * 90,
                videoCount: 36 + day / 6
            )
        }
        return DashboardSnapshot(channelTitle: "Sample Channel", history: history)
    }()

    static let api = MockCreatorAPI(latency: .zero, dashboard: month)

    static let single = MockCreatorAPI(
        latency: .zero,
        dashboard: DashboardSnapshot(channelTitle: "Sample Channel", history: Array(SampleData.dashboard.history.suffix(1)))
    )
}

#Preview("Chart") {
    @Previewable @State var scrubbed: ChannelSeries.Point?
    let history = ChannelDetailPreviewData.month.history
    if let window = ChannelSeries.window(history, range: .month) {
        ChannelChart(
            points: ChannelSeries.points(history, metric: .views, range: .month),
            metric: .views, window: window,
            publishDays: ChannelSeries.publishDays(SampleData.publishedVideos, in: window),
            scrubbed: $scrubbed, onOpenVideo: { _ in }
        )
        .padding(Theme.Space.base)
        .background(Theme.Palette.background)
        .preferredColorScheme(.dark)
    }
}
