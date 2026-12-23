//
//  InsightDetailSheet.swift
//  CreatorOS
//
//  One insight, in full: its label, message, evidence, the chart when the
//  server sent real trendData, and the one next step its id maps to
//  (GrowthStep; unknown ids show no button). For advice, the creator's
//  progress: Trying, Done or Not for Me, and after Done one optional
//  question, "What happened?", saved word for word to Channel Memory.
//

import SwiftUI

struct InsightDetailSheet: View {
    let insight: CoachInsight
    let model: CoachModel
    /// The step to run once the sheet has closed.
    let onStep: (GrowthStep) -> Void

    @Environment(\.dismiss) private var dismiss

    private var step: GrowthStep? { model.step(for: insight) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Space.lg) {
                    InsightBadge(kind: insight.type, confidence: insight.confidence)
                    Text(insight.message)
                        .font(Theme.Font.h3)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                    evidence
                    chart
                    if let step {
                        Button {
                            onStep(step)
                            dismiss()
                        } label: {
                            Label(step.title, systemImage: step.systemImage)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.creatorPrimary)
                        .accessibilityHint(step.hint)
                    }
                    if GrowthAdvice.isAdvice(insight) {
                        ProgressPicker(insight: insight, model: model)
                    }
                }
                .padding(Theme.Space.base)
            }
            .studioSheet(.full)
            .navigationTitle(insight.type.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    @ViewBuilder
    private var evidence: some View {
        if let evidence = insight.evidence, !evidence.isEmpty {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Text("Evidence")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                Text(evidence)
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
        } else if insight.type == .hypothesis {
            Text("A hypothesis: worth checking, not yet shown by your numbers.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Only real trendData; nothing is drawn without it.
    @ViewBuilder
    private var chart: some View {
        if let trend = insight.trendData, Sparkline.isPlottable(trend) {
            VStack(alignment: .leading, spacing: Theme.Space.xs) {
                Sparkline(
                    values: trend,
                    accessibilitySummary: "Trend: \(Sparkline.describe(trend, noun: "reports"))",
                    showsPoints: true
                )
                Text("Each dot is one report from YouTube.")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .accessibilityHidden(true)
            }
        }
    }
}

// MARK: - Progress

/// Trying, Done or Not for Me. Tapping the current one again clears it.
private struct ProgressPicker: View {
    let insight: CoachInsight
    let model: CoachModel

    private var current: InsightProgressLog.Status? { model.progress.status(of: insight.id) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Your Progress")
            RowGroup(InsightProgressLog.Status.allCases) { status in
                Button {
                    if status != .done { Haptics.selection() }
                    model.mark(insight, as: status)
                } label: {
                    HStack(spacing: Theme.Space.md) {
                        Image(systemName: status.systemImage)
                            .foregroundStyle(Theme.Palette.textMuted)
                            .accessibilityHidden(true)
                        Text(status.label)
                            .font(Theme.Font.bodyLarge)
                            .foregroundStyle(Theme.Palette.text)
                        Spacer(minLength: 0)
                        if current == status {
                            Image(systemName: "checkmark")
                                .font(Theme.Font.body.weight(.semibold))
                                .foregroundStyle(Theme.Palette.text)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(current == status ? .isSelected : [])
                .accessibilityHint(current == status ? "Tap again to unmark" : "")
            }
            if let entry = model.progress.entries[insight.id] {
                Text(entry.dateLine)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
            }
            if current == .done {
                LessonQuestion(insight: insight, model: model)
            }
            Text("Kept on this iPhone. Marking records what you did; Growth can't tell whether it changed your numbers.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// "What happened?": optional, saved word for word as the creator's lesson.
private struct LessonQuestion: View {
    let insight: CoachInsight
    let model: CoachModel

    @State private var answer = ""
    @State private var isSaving = false
    @State private var isSaved = false
    @State private var error: String?

    private var isBlank: Bool { answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("What happened?")
                .font(Theme.Font.section)
                .foregroundStyle(Theme.Palette.text)
            Text("Optional. Saved to Channel Memory word for word, as your own lesson.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            if isSaved {
                Label("Saved to Channel Memory", systemImage: "checkmark.circle")
                    .font(Theme.Font.body)
                    .foregroundStyle(Theme.Palette.teal)
            } else {
                TextField("In your words", text: $answer, axis: .vertical)
                    .font(Theme.Font.writing)
                    .lineLimit(3...8)
                    .textFieldStyle(.plain)
                    .cardSurface()
                    .accessibilityLabel("What happened?")
                Button {
                    save()
                } label: {
                    if isSaving {
                        ProgressView().accessibilityLabel("Saving")
                    } else {
                        Text("Save to Channel Memory")
                    }
                }
                .buttonStyle(.creatorSecondary)
                .disabled(isBlank || isSaving)
                if let error {
                    Text(error)
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.danger)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func save() {
        isSaving = true
        error = nil
        Task {
            if await model.saveLesson(answer, about: insight) {
                isSaved = true
            } else {
                error = model.errorMessage ?? "The lesson didn't save. Try again."
                model.errorMessage = nil
            }
            isSaving = false
        }
    }
}

#Preview("Insight detail") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            InsightDetailSheet(
                insight: SampleData.insights[2],
                model: CoachModel(api: MockCreatorAPI(latency: .zero), progress: InsightProgressLog(owner: .device)),
                onStep: { _ in }
            )
        }
        .preferredColorScheme(.dark)
}

#Preview("Insight detail, pattern") {
    Color.clear
        .sheet(isPresented: .constant(true)) {
            InsightDetailSheet(
                insight: SampleData.insights[1],
                model: CoachModel(api: MockCreatorAPI(latency: .zero), progress: InsightProgressLog(owner: .device)),
                onStep: { _ in }
            )
        }
        .preferredColorScheme(.dark)
}
