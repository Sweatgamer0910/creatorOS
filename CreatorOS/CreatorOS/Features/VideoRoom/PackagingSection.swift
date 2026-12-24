//
//  PackagingSection.swift
//  CreatorOS
//
//  The room's Packaging: title options and a thumbnail brief from the
//  Packager (words only, never images), and a thumbnail check that measures
//  a picked image on device. The Packager never claims anything about
//  click-through. Proposals come one at a time in a ProposalDeck: the
//  titles deck has the section's amber; the brief's deck takes it only
//  when no titles are waiting.
//

import PhotosUI
import SwiftUI

struct PackagingSection: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            RoomSectionTitle(title: "Packaging", systemImage: Teammate.packager.systemImage)
            TitlesBlock(model: model, onEdit: onEdit)
            ThumbnailBriefBlock(model: model, onEdit: onEdit)
            ThumbnailCheckView()
        }
    }
}

// MARK: - Titles

private struct TitlesBlock: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void

    private var kept: [String] { model.room?.titleOptions ?? [] }
    private var proposals: [Contribution] { model.packagingProposals(for: .titleOptions) }
    private var isWriting: Bool { model.work?.job == .packaging(.titles) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Titles")
            if !kept.isEmpty {
                KeptTitles(titles: kept)
            }
            if let work = model.work, isWriting {
                TeammateWorking(work: work)
            }
            if !proposals.isEmpty {
                ProposalDeck(
                    items: proposals,
                    noun: "title",
                    primaryTitle: "Keep",
                    compareText: { PackagingText.title(from: $0.body) },
                    onPrimary: { accept($0, model: model) },
                    onEdit: onEdit,
                    onSkip: model.skip
                ) { proposal in
                    PackagerPage(contribution: proposal, isSample: model.usesSampleAnswers)
                }
                .cardSurface()
            }
            SkipUndo(model: model, target: .titleOptions, text: "Title skipped.")
            if proposals.isEmpty && !isWriting && model.availability.isReady {
                Button(kept.isEmpty ? "Ask the Packager for Five Titles" : "Five More Titles",
                       systemImage: Teammate.packager.systemImage,
                       action: model.askForTitles)
                    .buttonStyle(SecondaryButtonStyle())
                    .disabled(model.work != nil)
            }
        }
    }
}

/// The titles the creator kept: theirs now, so no teammate label.
private struct KeptTitles: View {
    let titles: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Label("Your title options", systemImage: "checkmark.circle")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.teal)
            ForEach(titles, id: \.self) { title in
                Text(title)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }
}

// MARK: - Thumbnail brief

private struct ThumbnailBriefBlock: View {
    let model: RoomResearchModel
    let onEdit: (Contribution) -> Void

    private var current: String { model.room?.thumbnailBrief ?? "" }
    private var proposals: [Contribution] { model.packagingProposals(for: .thumbnail) }
    private var isWriting: Bool { model.work?.job == .packaging(.thumbnailBrief) }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Thumbnail Brief")
            if !current.isEmpty {
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Label("Your thumbnail brief", systemImage: "checkmark.circle")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.teal)
                    Text(current)
                        .font(Theme.Font.bodyLarge)
                        .foregroundStyle(Theme.Palette.text)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .cardSurface()
            }
            if let work = model.work, isWriting {
                TeammateWorking(work: work)
            }
            if !proposals.isEmpty {
                ProposalDeck(
                    items: proposals,
                    noun: "brief",
                    primaryTitle: "Use This Brief",
                    // The titles deck has the amber while it's waiting.
                    prominence: model.packagingProposals(for: .titleOptions).isEmpty ? .primary : .secondary,
                    compareText: \.body,
                    onPrimary: { accept($0, model: model) },
                    onEdit: onEdit,
                    onSkip: model.skip
                ) { proposal in
                    PackagerPage(contribution: proposal, isSample: model.usesSampleAnswers)
                }
                .cardSurface()
            }
            SkipUndo(model: model, target: .thumbnail, text: "Thumbnail brief skipped.")
            if proposals.isEmpty && !isWriting && model.availability.isReady {
                VStack(alignment: .leading, spacing: Theme.Space.sm) {
                    Text("In words only: the subject, the emotion, at most four words of text, and colors. The Packager doesn't make images.")
                        .font(Theme.Font.caption)
                        .foregroundStyle(Theme.Palette.textMuted)
                        .fixedSize(horizontal: false, vertical: true)
                    Button(current.isEmpty ? "Ask for a Thumbnail Brief" : "Another Thumbnail Brief",
                           systemImage: "rectangle.and.text.magnifyingglass",
                           action: model.askForThumbnailBrief)
                        .buttonStyle(SecondaryButtonStyle())
                        .disabled(model.work != nil)
                }
            }
        }
    }
}

/// One Packager proposal in a deck: who, its label, the text and why.
private struct PackagerPage: View {
    let contribution: Contribution
    let isSample: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            HStack(spacing: Theme.Space.sm) {
                TeammateGlyph(teammate: contribution.author)
                Text(contribution.author.roleName)
                    .font(Theme.Font.h3)
                    .foregroundStyle(Theme.Palette.text)
                if isSample {
                    Text("Sample")
                        .font(Theme.Font.eyebrow)
                        .foregroundStyle(Theme.Palette.textMuted)
                }
            }
            .accessibilityElement(children: .combine)
            InsightBadge(kind: contribution.kind, confidence: contribution.confidence)
            Text(contribution.body)
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            EvidenceLine(evidence: contribution.evidence)
        }
    }
}

/// "Title skipped. Undo" for a few seconds after a skip.
struct SkipUndo: View {
    let model: RoomResearchModel
    let target: ContributionTarget
    let text: String

    var body: some View {
        if model.skipped?.target == target {
            UndoLine(text: text, onUndo: model.undoSkip)
                .transition(.opacity)
        }
    }
}

@MainActor
private func accept(_ proposal: Contribution, model: RoomResearchModel) {
    Task {
        do {
            try await model.acceptPackaging(proposal)
        } catch {
            model.errorMessage = ChannelMemoryModel.message(for: error)
        }
    }
}

// MARK: - Thumbnail check

/// Pick a thumbnail from Photos and see what Vision measures. Runs on this
/// iPhone; the image isn't uploaded or kept.
struct ThumbnailCheckView: View {
    private enum Phase {
        case idle
        case measuring
        case measured(UIImage?, ThumbnailMeasurement)
        case failed(String)
    }

    @State private var pick: PhotosPickerItem?
    @State private var phase: Phase = .idle

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            SectionHeader("Thumbnail Check")
            Text("Measured on this iPhone with Vision, not by AI: how big the text is and how much it stands out. The image isn't uploaded or saved.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            PhotosPicker(selection: $pick, matching: .images, photoLibrary: .shared()) {
                Label(isMeasured ? "Check Another Image" : "Check a Thumbnail", systemImage: "photo.badge.checkmark")
            }
            .buttonStyle(SecondaryButtonStyle())
            result
        }
        .onChange(of: pick) { _, item in
            guard let item else { return }
            Task { await measure(item) }
        }
        .sensoryFeedback(.success, trigger: isMeasured) { _, measured in measured }
    }

    private var isMeasured: Bool {
        if case .measured = phase { true } else { false }
    }

    @ViewBuilder
    private var result: some View {
        switch phase {
        case .idle:
            EmptyView()
        case .measuring:
            ProgressView("Measuring…")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        case .measured(let image, let measurement):
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
                    .accessibilityLabel("The thumbnail you picked, \(measurement.width) by \(measurement.height) pixels")
            }
            ForEach(measurement.facts) { InsightCard(insight: $0) }
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
    }

    private func measure(_ item: PhotosPickerItem) async {
        phase = .measuring
        do {
            guard let data = try await item.loadTransferable(type: Data.self) else {
                throw ThumbnailCheck.CheckError.unreadableImage
            }
            let measurement = try await ThumbnailCheck.measure(imageData: data)
            phase = .measured(UIImage(data: data), measurement)
        } catch {
            phase = .failed(ChannelMemoryModel.message(for: error))
            Haptics.error()
        }
    }
}

#Preview("Packaging") {
    NavigationStack {
        RoomResearchView(idea: SampleData.ideas[0])
    }
    .environment(\.creatorAPI, MockCreatorAPI(latency: .zero))
    .environment(\.teamEngine, MockTeamEngine(wordDelay: .zero))
    .preferredColorScheme(.dark)
}

#Preview("Packaging section") {
    @Previewable @State var model = RoomResearchModel(
        idea: SampleData.ideas[0],
        api: MockCreatorAPI(latency: .zero),
        engine: MockTeamEngine(wordDelay: .zero)
    )
    ScrollView {
        PackagingSection(model: model, onEdit: { _ in })
            .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .task { await model.load() }
    .preferredColorScheme(.dark)
}
