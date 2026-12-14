//
//  DiagnosticsLog.swift
//  CreatorOS
//
//  Hangs, crashes and launch times from MetricKit, kept on this iPhone.
//  iOS hands the app its reports (at most once a day, and on the next
//  launch after a crash); each is logged and saved as JSON in Application
//  Support/Diagnostics, newest 30. No third-party analytics: nothing leaves
//  the device unless the creator shares a report from Settings.
//
//  MetricKit works on any iPhone, without the paid developer program. It
//  doesn't deliver in the Simulator; on a device, Xcode's Debug › Simulate
//  MetricKit Payloads sends a test one.
//

import Foundation
import MetricKit
import os

nonisolated final class DiagnosticsLog: NSObject, MXMetricManagerSubscriber, Sendable {

    static let shared = DiagnosticsLog()
    /// Reports kept; older ones are deleted.
    static let keepNewest = 30

    nonisolated enum Kind: String, Sendable {
        case diagnostic, metrics
    }

    /// A saved report, for the list in Settings.
    nonisolated struct Report: Identifiable, Hashable, Sendable {
        let url: URL
        let kind: Kind
        let date: Date
        var id: URL { url }
    }

    let folder: URL
    private let logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "CreatorOS", category: "MetricKit")

    init(folder: URL = DiagnosticsLog.defaultFolder) {
        self.folder = folder
    }

    static var defaultFolder: URL {
        URL.applicationSupportDirectory.appending(path: "Diagnostics", directoryHint: .isDirectory)
    }

    /// Called once at launch. Also saves anything iOS gathered while the
    /// app wasn't listening (a crash ends the process before delivery).
    func install() {
        MXMetricManager.shared.add(self)
        let past = MXMetricManager.shared.pastDiagnosticPayloads
        if !past.isEmpty { didReceive(past) }
    }

    // MARK: MXMetricManagerSubscriber

    func didReceive(_ payloads: [MXDiagnosticPayload]) {
        for payload in payloads {
            let crashes = payload.crashDiagnostics ?? []
            let hangs = payload.hangDiagnostics ?? []
            let cpu = payload.cpuExceptionDiagnostics?.count ?? 0
            let disk = payload.diskWriteExceptionDiagnostics?.count ?? 0
            logger.error("""
                Diagnostics: \(crashes.count, privacy: .public) crashes, \(hangs.count, privacy: .public) hangs, \
                \(cpu, privacy: .public) CPU and \(disk, privacy: .public) disk-write exceptions
                """)
            for hang in hangs {
                let seconds = hang.hangDuration.converted(to: .seconds).value
                logger.error("Hang of \(seconds, format: .fixed(precision: 2), privacy: .public) s")
            }
            for crash in crashes {
                let signal = crash.signal?.intValue ?? 0
                let type = crash.exceptionType?.intValue ?? 0
                logger.fault("Crash: signal \(signal, privacy: .public), exception type \(type, privacy: .public)")
            }
            save(payload.jsonRepresentation(), kind: .diagnostic, ending: payload.timeStampEnd)
        }
    }

    func didReceive(_ payloads: [MXMetricPayload]) {
        for payload in payloads {
            logger.notice("Daily metrics received for \(payload.latestApplicationVersion, privacy: .public)")
            save(payload.jsonRepresentation(), kind: .metrics, ending: payload.timeStampEnd)
        }
    }

    // MARK: Saved reports

    /// Newest first.
    func reports() -> [Report] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return urls.compactMap(Self.report(at:)).sorted { $0.date > $1.date }
    }

    func deleteAll() {
        try? FileManager.default.removeItem(at: folder)
    }

    /// One file per payload, named by kind and end time, so a payload
    /// delivered twice (live, then as a past payload) is saved once.
    func save(_ json: Data, kind: Kind, ending: Date) {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let name = "\(kind.rawValue)-\(Int(ending.timeIntervalSince1970)).json"
            try json.write(to: folder.appending(path: name), options: .atomic)
            prune()
        } catch {
            logger.error("Couldn't save a MetricKit report: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func prune() {
        for old in reports().dropFirst(Self.keepNewest) {
            try? FileManager.default.removeItem(at: old.url)
        }
    }

    /// Reads "<kind>-<seconds>.json".
    static func report(at url: URL) -> Report? {
        let parts = url.deletingPathExtension().lastPathComponent.split(separator: "-")
        guard url.pathExtension == "json", parts.count == 2,
              let kind = Kind(rawValue: String(parts[0])),
              let seconds = TimeInterval(parts[1]) else { return nil }
        return Report(url: url, kind: kind, date: Date(timeIntervalSince1970: seconds))
    }
}
