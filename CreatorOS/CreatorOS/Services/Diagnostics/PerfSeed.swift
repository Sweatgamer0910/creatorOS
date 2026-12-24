//
//  PerfSeed.swift
//  CreatorOS
//
//  Long lists for profiling scrolling in Instruments. Compiled only when
//  the PERF_SEED flag is set on the command line, so it never ships:
//
//    xcodebuild ... -configuration Release \
//      SWIFT_ACTIVE_COMPILATION_CONDITIONS='$(inherited) PERF_SEED'
//
//  Adds 400 ideas, 150 scripts, one 3,000-word script and 200 pipeline
//  cards to the device store (marked as samples, so they're never
//  uploaded), once.
//

#if PERF_SEED
import Foundation
import UIKit
import os

@MainActor
enum PerfSeed {
    static let ideaCount = 400
    static let scriptCount = 150
    static let cardCount = 200
    private static let seededKey = "perfSeed.seeded"

    static func seedIfNeeded(_ store: LocalStore) {
        seedLongScriptIfNeeded(store)
        guard !UserDefaults.standard.bool(forKey: seededKey) else { return }
        let now = Date.now
        let ideas = (0..<ideaCount).map { index in
            Idea(
                id: "perf-idea-\(index)",
                title: "Idea \(index): what I learned filming \(index % 7 + 1) videos in a week",
                notes: index.isMultiple(of: 3) ? "Open on the result, then rewind. Keep the B-roll short and the outro under ten seconds." : nil,
                seriesId: index.isMultiple(of: 5) ? SampleData.series.first?.id : nil,
                episodeNumber: index.isMultiple(of: 5) ? index / 5 + 1 : nil,
                createdAt: now.addingTimeInterval(-Double(index) * 3600),
                updatedAt: now.addingTimeInterval(-Double(index) * 3600)
            )
        }
        let paragraph = "Week one felt easy. Week two the ideas ran dry, so I started filming whatever was in front of me. "
        let scripts = (0..<scriptCount).map { index in
            Script(
                id: "perf-script-\(index)", title: "Script \(index): a long video about consistency",
                hook: paragraph, intro: paragraph, body: String(repeating: paragraph, count: 20), outro: paragraph,
                hookComplete: true, introComplete: index.isMultiple(of: 2), bodyComplete: false, outroComplete: false,
                ideaId: nil, updatedAt: now.addingTimeInterval(-Double(index) * 3600)
            )
        }
        let cards = (0..<cardCount).map { index in
            ContentItem(
                id: "perf-card-\(index)", title: "Video \(index)",
                status: PipelineStatus.allCases[index % PipelineStatus.allCases.count],
                dueDate: Calendar.current.date(byAdding: .day, value: index % 30, to: now)
            )
        }
        store.seedIfNeeded(ideas, kind: .idea, id: \.id)
        store.seedIfNeeded(scripts, kind: .script, id: \.id)
        store.seedIfNeeded(cards, kind: .contentItem, id: \.id)
        store.commit()
        UserDefaults.standard.set(true, forKey: seededKey)
    }

    /// One 3,000-word script, for typing lag in the editor: 150 paragraphs
    /// of 20 words, most of them in the body. Newest, so it's first.
    private static func seedLongScriptIfNeeded(_ store: LocalStore) {
        let key = "perfSeed.longScript"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        let paragraph = "Week one felt easy. Week two the ideas ran dry, so I started filming whatever was in front of me."
        func paragraphs(_ count: Int) -> String {
            Array(repeating: paragraph, count: count).joined(separator: "\n\n")
        }
        let script = Script(
            id: "perf-script-long", title: "A 3,000-word script",
            hook: paragraphs(2), intro: paragraphs(4), body: paragraphs(140), outro: paragraphs(4),
            hookComplete: false, introComplete: false, bodyComplete: false, outroComplete: false,
            ideaId: nil, updatedAt: .now.addingTimeInterval(60)
        )
        store.seedIfNeeded([script], kind: .script, id: \.id)
        store.commit()
        UserDefaults.standard.set(true, forKey: key)
    }

    /// `-perfScroll ideas` (or scripts, pipeline, coach): opens that tab,
    /// then scrolls its list top to bottom and back, like a steady
    /// fling. Marked with a signpost so Instruments can window on it.
    static func startAutoScrollIfRequested() {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-perfScroll"), index + 1 < args.count,
              let tab = AppTab(rawValue: args[index + 1]) else { return }
        Reminders.shared.requestedTab = tab
        Task {
            try? await Task.sleep(for: .seconds(3))
            guard let scrollView = largestScrollView() else { return }
            driver = ScrollDriver(scrollView: scrollView)
            driver?.start()
        }
    }

    private static var driver: ScrollDriver?

    private static func largestScrollView() -> UIScrollView? {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
            .filter { !$0.isHidden }
        var best: UIScrollView?
        func visit(_ view: UIView) {
            if let scroll = view as? UIScrollView, scroll.window != nil, !scroll.isHidden,
               scroll.contentSize.height > scroll.bounds.height * 2,
               scroll.contentSize.height > (best?.contentSize.height ?? 0) {
                best = scroll
            }
            view.subviews.forEach(visit)
        }
        windows.forEach(visit)
        return best
    }

    private static let logger = Logger(subsystem: PerformanceMarks.subsystem, category: "Performance")

    private final class ScrollDriver: NSObject {
        let scrollView: UIScrollView
        /// Points per second; a brisk fling.
        let speed: CGFloat = 4000
        var direction: CGFloat = 1
        var passes = 0
        var link: CADisplayLink?
        var interval: OSSignpostIntervalState?
        var lastTimestamp: CFTimeInterval?
        var gaps: [CFTimeInterval] = []

        init(scrollView: UIScrollView) { self.scrollView = scrollView }

        func start() {
            interval = PerformanceMarks.signposter.beginInterval("Auto scroll")
            link = CADisplayLink(target: self, selector: #selector(step))
            link?.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
            link?.add(to: .main, forMode: .common)
        }

        /// A frame that took more than 1.5 budgets missed at least one.
        func report(frameBudget: CFTimeInterval) {
            let missed = gaps.filter { $0 > frameBudget * 1.5 }
            let worst = Int((gaps.max() ?? 0) * 1000)
            let missedTime = Int(missed.reduce(0) { $0 + $1 - frameBudget } * 1000)
            PerfSeed.logger.notice("Auto scroll: \(self.gaps.count, privacy: .public) frames, \(missed.count, privacy: .public) long, worst \(worst, privacy: .public) ms, \(missedTime, privacy: .public) ms over budget")
        }

        @objc func step(_ link: CADisplayLink) {
            let dt = link.targetTimestamp - link.timestamp
            if let lastTimestamp { gaps.append(link.timestamp - lastTimestamp) }
            lastTimestamp = link.timestamp
            let maxY = max(0, scrollView.contentSize.height - scrollView.bounds.height + scrollView.adjustedContentInset.bottom)
            let minY = -scrollView.adjustedContentInset.top
            var y = scrollView.contentOffset.y + direction * speed * CGFloat(dt)
            if y >= maxY { y = maxY; direction = -1; passes += 1 }
            if y <= minY { y = minY; direction = 1; passes += 1 }
            scrollView.contentOffset.y = y
            if passes >= 2 {
                link.invalidate()
                if let interval { PerformanceMarks.signposter.endInterval("Auto scroll", interval) }
                report(frameBudget: dt)
            }
        }
    }
}
#endif
