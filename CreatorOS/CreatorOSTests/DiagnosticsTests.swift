//
//  DiagnosticsTests.swift
//  CreatorOSTests
//
//  MetricKit reports kept on this iPhone (DiagnosticsLog) and the launch
//  timing (PerformanceMarks).
//

import Foundation
import Testing
@testable import CreatorOS

@Suite("Diagnostics")
struct DiagnosticsTests {

    private func freshLog() -> DiagnosticsLog {
        DiagnosticsLog(folder: URL.temporaryDirectory.appending(path: "diagnostics-\(UUID().uuidString)"))
    }

    @Test func reportsAreSavedNewestFirstAndReadBack() {
        let log = freshLog()
        defer { log.deleteAll() }
        let older = Date(timeIntervalSince1970: 1_800_000_000)
        let newer = older.addingTimeInterval(86_400)
        log.save(Data("{}".utf8), kind: .metrics, ending: older)
        log.save(Data("{}".utf8), kind: .diagnostic, ending: newer)
        let reports = log.reports()
        #expect(reports.map(\.kind) == [.diagnostic, .metrics])
        #expect(reports.first?.date == newer)
    }

    @Test func aPayloadDeliveredTwiceIsSavedOnce() {
        let log = freshLog()
        defer { log.deleteAll() }
        let end = Date(timeIntervalSince1970: 1_800_000_000)
        log.save(Data("{\"a\":1}".utf8), kind: .diagnostic, ending: end)
        log.save(Data("{\"a\":1}".utf8), kind: .diagnostic, ending: end)
        #expect(log.reports().count == 1)
    }

    @Test func onlyTheNewestAreKept() {
        let log = freshLog()
        defer { log.deleteAll() }
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        for day in 0..<(DiagnosticsLog.keepNewest + 5) {
            log.save(Data("{}".utf8), kind: .metrics, ending: start.addingTimeInterval(Double(day) * 86_400))
        }
        let reports = log.reports()
        #expect(reports.count == DiagnosticsLog.keepNewest)
        #expect(reports.last?.date == start.addingTimeInterval(5 * 86_400))
    }

    @Test func otherFilesInTheFolderAreIgnored() {
        #expect(DiagnosticsLog.report(at: URL(filePath: "/tmp/notes.txt")) == nil)
        #expect(DiagnosticsLog.report(at: URL(filePath: "/tmp/crash-abc.json")) == nil)
        #expect(DiagnosticsLog.report(at: URL(filePath: "/tmp/metrics-1800000000.json"))?.kind == .metrics)
    }

    @Test func theProcessStartIsKnownAndInThePast() throws {
        let start = try #require(PerformanceMarks.processStart())
        #expect(start <= .now)
        #expect(Date.now.timeIntervalSince(start) < 24 * 3600)
    }
}
