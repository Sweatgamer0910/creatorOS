//
//  DiagnosticsView.swift
//  CreatorOS
//
//  Settings › Diagnostics: the hang, crash and launch reports iOS gave the
//  app (DiagnosticsLog), newest first. Each can be shared as JSON, for
//  example to send to Ayaan by email. Nothing is uploaded automatically.
//

import SwiftUI

struct DiagnosticsView: View {
    var log: DiagnosticsLog = .shared
    @State private var reports: [DiagnosticsLog.Report] = []
    @State private var isConfirmingDelete = false

    var body: some View {
        List {
            if reports.isEmpty {
                EmptyStateView(
                    systemImage: "stethoscope",
                    title: "No reports yet",
                    message: "iOS sends CreatorOS a report at most once a day, and after a crash or a hang. They're saved here, on this iPhone only."
                )
                .listRowBackground(Color.clear)
            } else {
                Section {
                    ForEach(reports) { report in
                        DiagnosticsRow(report: report)
                    }
                } footer: {
                    Text("The newest \(DiagnosticsLog.keepNewest) are kept. Sharing sends the report as a JSON file; it holds timings and call stacks, not your scripts or ideas.")
                }
                Section {
                    Button("Delete All Reports", role: .destructive) { isConfirmingDelete = true }
                        .confirmationDialog("Delete all diagnostic reports?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                            Button("Delete All", role: .destructive) {
                                log.deleteAll()
                                Task { await reload() }
                            }
                        }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .background(Theme.Palette.background)
        .navigationTitle("Diagnostics")
        .navigationBarTitleDisplayMode(.inline)
        .task { await reload() }
        .refreshable { await reload() }
    }

    /// Lists the folder off the main thread.
    private func reload() async {
        let log = log
        reports = await Task.detached(priority: .userInitiated) { log.reports() }.value
    }
}

private struct DiagnosticsRow: View {
    let report: DiagnosticsLog.Report
    /// One width for both symbols, so the titles line up.
    @ScaledMetric(relativeTo: .body) private var symbolColumn = Theme.Onboarding.symbolColumn

    var body: some View {
        ShareLink(item: report.url) {
            HStack(spacing: Theme.Space.md) {
                Image(systemName: report.kind == .diagnostic ? "exclamationmark.triangle" : "chart.bar")
                    .foregroundStyle(report.kind == .diagnostic ? Theme.Palette.accent : Theme.Palette.textMuted)
                    .frame(width: symbolColumn)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    Text(report.kind == .diagnostic ? "Hangs and crashes" : "Daily metrics")
                        .font(Theme.Font.body)
                        .foregroundStyle(Theme.Palette.text)
                    Text(report.date, format: .dateTime.day().month().year().hour().minute())
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
                Spacer(minLength: 0)
                Image(systemName: "square.and.arrow.up")
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: Theme.Size.minTapTarget)
        }
        .accessibilityHint("Shares the report as a file")
    }
}

#Preview("Diagnostics") {
    let folder = URL.temporaryDirectory.appending(path: "diagnostics-preview")
    let log = DiagnosticsLog(folder: folder)
    // Fixed dates, so re-rendering the preview doesn't add more.
    let day = Date(timeIntervalSince1970: 1_797_000_000)
    log.deleteAll()
    log.save(Data("{}".utf8), kind: .diagnostic, ending: day)
    log.save(Data("{}".utf8), kind: .metrics, ending: day.addingTimeInterval(-86_400))
    return NavigationStack { DiagnosticsView(log: log) }
        .preferredColorScheme(.dark)
}

#Preview("Diagnostics, empty") {
    NavigationStack {
        DiagnosticsView(log: DiagnosticsLog(folder: URL.temporaryDirectory.appending(path: "diagnostics-empty")))
    }
    .preferredColorScheme(.dark)
}
