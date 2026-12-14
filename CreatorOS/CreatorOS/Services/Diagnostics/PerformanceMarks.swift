//
//  PerformanceMarks.swift
//  CreatorOS
//
//  Signposts for the moments that matter to speed, so they show up in
//  Instruments (Points of Interest) and in MetricKit's daily report on a
//  real iPhone. Nothing leaves the device.
//
//  "Launch to first content" runs from the app's init to the first tab
//  showing the creator's work from the local store (Home, or the tab a
//  reminder opened). The log line also gives the time
//  since the process started, which includes the system's part of launch.
//

import Darwin
import Foundation
import MetricKit
import os

@MainActor
enum PerformanceMarks {

    static let subsystem = Bundle.main.bundleIdentifier ?? "CreatorOS"
    /// Shown in Instruments under Points of Interest.
    static let signposter = OSSignposter(subsystem: subsystem, category: .pointsOfInterest)
    /// Aggregated by MetricKit into the daily metric payload.
    static let metricLog = MXMetricManager.makeLogHandle(category: "Launch")
    private static let logger = Logger(subsystem: subsystem, category: "Performance")

    private static var launch: OSSignpostIntervalState?
    private static var hasReportedFirstContent = false

    /// Called first thing in the app's init.
    static func launchBegan() {
        guard launch == nil else { return }
        launch = signposter.beginInterval("Launch to first content")
        mxSignpost(.begin, log: metricLog, name: "LaunchToFirstContent")
        logSinceStart("App init")
    }

    /// A tab is showing the creator's work. Only the first call counts.
    static func firstContent() {
        guard !hasReportedFirstContent else { return }
        hasReportedFirstContent = true
        if let launch {
            signposter.endInterval("Launch to first content", launch)
            mxSignpost(.end, log: metricLog, name: "LaunchToFirstContent")
        }
        logSinceStart("First content")
    }

    private static func logSinceStart(_ moment: String) {
        guard let started = processStart() else { return }
        let ms = Int(Date.now.timeIntervalSince(started) * 1000)
        logger.notice("\(moment, privacy: .public) \(ms, privacy: .public) ms after the process started")
    }

    /// When the kernel started this process.
    nonisolated static func processStart() -> Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000)
    }
}
