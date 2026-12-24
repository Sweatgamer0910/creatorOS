//
//  ProposalDeck.swift
//  CreatorOS
//
//  Two or more proposals for the same thing (hooks, titles, thumbnail
//  briefs, lessons), one at a time: "2 of 5", previous and next, one
//  primary action, and Edit and Skip as quiet buttons. Compare lists them
//  all as plain text to pick from. A skip can be undone for a few seconds.
//
//  DESIGN.md rule 2: repeated items never each carry an amber button. The
//  deck shows one proposal, so it has one action, amber only when it's
//  the screen's main thing.
//

import SwiftUI

/// Which page the deck shows, and how it's counted. Pure, for tests.
nonisolated enum DeckPaging {
    /// The chosen page while it's still in the deck. If it left (used or
    /// skipped), the one that took its place, or the last one.
    static func index<ID: Equatable>(of chosen: ID?, in ids: [ID], lastIndex: Int) -> Int? {
        guard !ids.isEmpty else { return nil }
        if let chosen, let index = ids.firstIndex(of: chosen) { return index }
        return min(max(lastIndex, 0), ids.count - 1)
    }

    /// "2 of 5".
    static func counter(_ index: Int, of count: Int) -> String {
        "\(index + 1) of \(count)"
    }
}

struct ProposalDeck<Item: Identifiable, Page: View>: View {
    enum Prominence {
        /// Amber: the main thing on the screen.
        case primary
        /// Another deck or thing on the screen already has the amber.
        case secondary
    }

    let items: [Item]
    /// What one is called, for "Hook 2 of 3" when spoken.
    let noun: String
    let primaryTitle: String
    var prominence: Prominence = .primary
    /// The proposal as plain text, for Compare.
    let compareText: (Item) -> String
    /// A page that's done ("Saved to Channel Memory") shows this instead of
    /// its actions, while it holds before the deck moves on.
    var doneLabel: (Item) -> String? = { _ in nil }
    let onPrimary: (Item) -> Void
    var onEdit: ((Item) -> Void)?
    let onSkip: (Item) -> Void
    /// "Skipped. Undo", while a skip can still be taken back.
    var undo: (text: String, action: () -> Void)?
    @ViewBuilder let page: (Item) -> Page

    @State private var chosenID: Item.ID?
    @State private var lastIndex = 0
    @State private var isComparing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize

    private var index: Int? {
        DeckPaging.index(of: chosenID, in: items.map(\.id), lastIndex: lastIndex)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            if let index {
                let item = items[index]
                if items.count > 1 { header(at: index) }
                page(item)
                    .id(item.id)
                    .transition(.opacity)
                if let done = doneLabel(item) {
                    Label(done, systemImage: "checkmark.circle.fill")
                        .font(Theme.Font.body.weight(.medium))
                        .foregroundStyle(Theme.Palette.teal)
                        .frame(minHeight: Theme.Size.minTapTarget)
                        .transition(.opacity)
                } else {
                    actions(for: item)
                }
            }
            if let undo {
                UndoLine(text: undo.text, onUndo: undo.action)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: index)
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: undo?.text)
        .onChange(of: index) { _, now in
            if let now { lastIndex = now }
        }
        .sheet(isPresented: $isComparing) {
            DeckCompareSheet(
                noun: noun,
                texts: items.map(compareText),
                selected: index ?? 0,
                onPick: { go(to: $0) }
            )
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Header

    /// "2 of 5", Compare, previous and next. Stacked at accessibility
    /// sizes, so nothing is cut off.
    @ViewBuilder
    private func header(at index: Int) -> some View {
        let counter = Text(DeckPaging.counter(index, of: items.count))
            .font(Theme.Font.mono)
            .monospacedDigit()
            .foregroundStyle(Theme.Palette.textMuted)
            .contentTransition(.numericText(value: Double(index)))
            .accessibilityLabel("\(noun.capitalized) \(DeckPaging.counter(index, of: items.count))")
        let compare = Button("Compare") { isComparing = true }
            .buttonStyle(.creatorQuiet)
            .accessibilityHint("Lists every \(noun) as plain text to pick from")
        let arrows = HStack(spacing: Theme.Space.xs) {
            pageButton("Previous \(noun.capitalized)", systemImage: "chevron.left", target: index - 1)
            pageButton("Next \(noun.capitalized)", systemImage: "chevron.right", target: index + 1)
        }
        Group {
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Space.xs) { counter; compare; arrows }
            } else {
                HStack(spacing: Theme.Space.xs) { counter; Spacer(minLength: 0); compare; arrows }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: if index + 1 < items.count { go(to: index + 1) }
            case .decrement: if index > 0 { go(to: index - 1) }
            @unknown default: break
            }
        }
    }

    private func pageButton(_ label: String, systemImage: String, target: Int) -> some View {
        Button {
            Haptics.selection()
            go(to: target)
        } label: {
            Image(systemName: systemImage)
                .frame(width: Theme.Size.minTapTarget, height: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.creatorQuiet)
        .disabled(!items.indices.contains(target))
        .accessibilityLabel(label)
    }

    private func go(to target: Int) {
        guard items.indices.contains(target) else { return }
        withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
            chosenID = items[target].id
            lastIndex = target
        }
    }

    // MARK: Actions

    private func actions(for item: Item) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.sm) { buttons(for: item) }
            VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons(for: item) }
        }
    }

    @ViewBuilder
    private func buttons(for item: Item) -> some View {
        switch prominence {
        case .primary:
            Button(primaryTitle) { onPrimary(item) }
                .buttonStyle(.creatorPrimary)
        case .secondary:
            Button(primaryTitle) { onPrimary(item) }
                .buttonStyle(.creatorSecondary)
        }
        if let onEdit {
            Button("Edit") { onEdit(item) }
                .buttonStyle(.creatorQuiet)
        }
        Button("Skip") { onSkip(item) }
            .buttonStyle(.creatorQuiet)
            .accessibilityHint("Sets this \(noun) aside. You can undo it for a few seconds.")
    }
}

// MARK: - Compare

/// Every proposal as plain text, numbered. Tap one to show it in the deck.
private struct DeckCompareSheet: View {
    let noun: String
    let texts: [String]
    let selected: Int
    let onPick: (Int) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(Array(texts.enumerated()), id: \.offset) { index, text in
                    Button {
                        onPick(index)
                        dismiss()
                    } label: {
                        HStack(alignment: .firstTextBaseline, spacing: Theme.Space.md) {
                            Text("\(index + 1)")
                                .font(Theme.Font.mono)
                                .foregroundStyle(Theme.Palette.textMuted)
                            Text(text)
                                .font(Theme.Font.bodyLarge)
                                .foregroundStyle(Theme.Palette.text)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: 0)
                            if index == selected {
                                Image(systemName: "checkmark")
                                    .foregroundStyle(Theme.Palette.textMuted)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(minHeight: Theme.Size.minTapTarget)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(noun.capitalized) \(index + 1): \(text)")
                    .accessibilityAddTraits(index == selected ? .isSelected : [])
                    .accessibilityHint("Shows it in the deck")
                }
            }
            .scrollContentBackground(.hidden)
            .navigationTitle("Compare")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .studioSheet(.half)
    }
}

// MARK: - Previews

private struct DeckPreviewItem: Identifiable {
    let id: Int
    let text: String
}

private struct DeckPreview: View {
    @State private var items = [
        DeckPreviewItem(id: 1, text: "I quit my phone for 30 days. Here's what came back."),
        DeckPreviewItem(id: 2, text: "Thirty days, no phone. Week two broke me."),
        DeckPreviewItem(id: 3, text: "What a month without a phone did to my attention."),
    ]
    @State private var skipped: DeckPreviewItem?

    var body: some View {
        ProposalDeck(
            items: items,
            noun: "title",
            primaryTitle: "Keep",
            compareText: \.text,
            onPrimary: { item in items.removeAll { $0.id == item.id } },
            onEdit: { _ in },
            onSkip: { item in
                skipped = item
                items.removeAll { $0.id == item.id }
            },
            undo: skipped.map { item in
                ("Title skipped.", {
                    items.append(item)
                    items.sort { $0.id < $1.id }
                    skipped = nil
                })
            }
        ) { item in
            VStack(alignment: .leading, spacing: Theme.Space.md) {
                InsightBadge(kind: .hypothesis, confidence: .exploratory)
                Text(item.text)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .fixedSize(horizontal: false, vertical: true)
                EvidenceLine(evidence: ["Your last three titles that held viewers all started with a number, and so does this one."])
            }
        }
        .cardSurface()
        .padding(Theme.Space.base)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.Palette.background)
    }
}

#Preview("Proposal deck") {
    DeckPreview()
        .preferredColorScheme(.dark)
}

#Preview("Proposal deck, AX5") {
    DeckPreview()
        .dynamicTypeSize(.accessibility5)
        .preferredColorScheme(.dark)
}
