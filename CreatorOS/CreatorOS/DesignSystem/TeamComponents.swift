//
//  TeamComponents.swift
//  CreatorOS
//
//  Building blocks for the AI team (CLAUDE.md, "The team"):
//
//  - ContributionCard: one teammate's proposal, always labeled, with
//    Accept, Edit and Dismiss (never amber). The creator is the director.
//  - EvidenceLine: the "why", in full on tap. UndoLine: a few seconds to
//    take a decision back.
//  - TeammatePresence: "Writer is drafting the hook…" while a draft streams.
//  - StreamingText: streamed text settling in line by line.
//  - TeamUnavailableView: why drafting is off, and what still works.
//
//  Teammates are shown by role, glyph and tint only. No names, faces or
//  avatars, and nothing that suggests a person is there.
//

import SwiftUI

// MARK: - Teammate glyph

/// The teammate's SF Symbol in a soft circle of its tint.
struct TeammateGlyph: View {
    let teammate: Teammate
    /// Grows with the person's text size.
    @ScaledMetric(relativeTo: .footnote) private var size = Theme.Size.teammateGlyph

    var body: some View {
        Image(systemName: teammate.systemImage)
            .font(Theme.Font.caption.weight(.semibold))
            .foregroundStyle(teammate.tint)
            .frame(width: size, height: size)
            .background(Circle().fill(teammate.tint.opacity(Theme.Tint.glyphFill)))
            .accessibilityHidden(true)
    }
}

// MARK: - Contribution card

/// One teammate's proposal. While it's proposed it offers Accept, Edit and
/// Dismiss; afterwards it shows what the creator decided.
struct ContributionCard: View {
    let contribution: Contribution
    /// True for MockTeamEngine output: the card says it's a sample.
    var isSample = false
    /// "Got It" suits a note that changes nothing; drafts say "Accept".
    var acceptTitle = "Accept"
    /// Notes have nothing to pull into the page, so they hide Edit.
    var allowsEdit = true
    var onAccept: () -> Void = {}
    var onEdit: () -> Void = {}
    var onDismiss: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isProposed: Bool { contribution.status == .proposed }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            ContributionHeader(contribution: contribution, isSample: isSample)
            InsightBadge(kind: contribution.kind, confidence: contribution.confidence)
            Text(contribution.body)
                .font(Theme.Font.bodyLarge)
                // Dismissed reads as set aside, but every line stays above
                // 4.5:1 (dimming the whole card took muted text to 2.9:1).
                .foregroundStyle(contribution.status == .dismissed ? Theme.Palette.textMuted : Theme.Palette.text)
                .fixedSize(horizontal: false, vertical: true)
            EvidenceLine(evidence: contribution.evidence)
            if isProposed {
                ContributionActions(
                    acceptTitle: acceptTitle,
                    allowsEdit: allowsEdit,
                    onAccept: onAccept,
                    onEdit: onEdit,
                    onDismiss: onDismiss
                )
                .transition(.opacity)
            } else {
                ContributionOutcome(status: contribution.status)
                    .transition(.opacity)
            }
        }
        .cardSurface()
        .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: contribution.status)
        // Haptics follow the real state change, not the tap, so a failed
        // save doesn't buzz as if it worked.
        .sensoryFeedback(trigger: contribution.status) { _, status in
            switch status {
            case .accepted, .edited: .success
            case .dismissed, .proposed: nil
            }
        }
        .accessibilityElement(children: .contain)
    }
}

private struct ContributionHeader: View {
    let contribution: Contribution
    let isSample: Bool
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Group {
            // At accessibility text sizes the pieces stack, so role names
            // never break mid-word.
            if typeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: Theme.Space.xs) {
                    TeammateGlyph(teammate: contribution.author)
                    role
                    target
                    sampleChip
                }
            } else {
                HStack(spacing: Theme.Space.sm) {
                    TeammateGlyph(teammate: contribution.author)
                    role
                    target
                    Spacer(minLength: Theme.Space.sm)
                    sampleChip
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(contribution.author.roleName), on \(contribution.target.label.lowercased())"
                + (isSample ? ". Sample answer" : "")
        )
    }

    private var role: some View {
        Text(contribution.author.roleName)
            .font(Theme.Font.h3)
            .foregroundStyle(Theme.Palette.text)
    }

    private var target: some View {
        Text("on \(contribution.target.label.lowercased())")
            .font(Theme.Font.caption)
            .foregroundStyle(Theme.Palette.textMuted)
    }

    @ViewBuilder
    private var sampleChip: some View {
        if isSample {
            Text("Sample")
                .font(Theme.Font.eyebrow)
                .foregroundStyle(Theme.Palette.textMuted)
                .padding(.horizontal, Theme.Space.sm)
                .padding(.vertical, Theme.Space.xs)
                .overlay(Capsule().strokeBorder(Theme.Palette.border))
        }
    }
}

/// The "why": one line until tapped, then every piece of evidence in
/// full. With no evidence, it says so plainly.
struct EvidenceLine: View {
    let evidence: [String]
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if evidence.isEmpty {
            Label("No evidence yet. Treat this as a guess.", systemImage: "questionmark.circle")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            Button {
                withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) { isExpanded.toggle() }
            } label: {
                Label {
                    VStack(alignment: .leading, spacing: Theme.Space.xs) {
                        if isExpanded {
                            ForEach(Array(evidence.enumerated()), id: \.offset) { index, line in
                                Text(index == 0 ? "Why: \(line)" : line)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        } else {
                            Text("Why: \(evidence[0])")
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                } icon: {
                    Image(systemName: "text.quote")
                }
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .multilineTextAlignment(.leading)
                .frame(minHeight: Theme.Size.minTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Evidence: \(evidence.joined(separator: ". "))")
            .accessibilityHint(isExpanded ? "Shows less" : "Shows the evidence in full")
        }
    }
}

/// "Dismissed. Undo" where the thing was, for a few seconds.
struct UndoLine: View {
    let text: String
    let onUndo: () -> Void

    var body: some View {
        HStack(spacing: Theme.Space.sm) {
            Text(text)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: Theme.Space.sm)
            Button("Undo", action: onUndo)
                .font(Theme.Font.caption.weight(.semibold))
                .foregroundStyle(Theme.Palette.text)
                .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
                .accessibilityHint("Takes it back")
        }
        .accessibilityElement(children: .contain)
        .onAppear { AccessibilityNotification.Announcement("\(text) Undo is available.").post() }
    }
}

private struct ContributionActions: View {
    let acceptTitle: String
    let allowsEdit: Bool
    let onAccept: () -> Void
    let onEdit: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        // Side by side when they fit; stacked at large text sizes.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Space.sm) { buttons }
            VStack(alignment: .leading, spacing: Theme.Space.sm) { buttons }
        }
    }

    @ViewBuilder
    private var buttons: some View {
        // Never amber: cards repeat down a screen, and only one thing on a
        // screen is amber (DESIGN.md rule 2). Decks carry the amber choice.
        Button(acceptTitle, action: onAccept)
            .buttonStyle(.creatorSecondary)
        if allowsEdit {
            Button("Edit", action: onEdit)
                .buttonStyle(.creatorQuiet)
        }
        Button("Dismiss", action: onDismiss)
            .buttonStyle(.creatorQuiet)
    }
}

private struct ContributionOutcome: View {
    let status: ContributionStatus

    var body: some View {
        Label(text, systemImage: systemImage)
            .font(Theme.Font.caption)
            .foregroundStyle(status == .dismissed ? Theme.Palette.textMuted : Theme.Palette.teal)
    }

    private var text: String {
        switch status {
        case .accepted: "Accepted"
        case .edited: "Accepted with your edits"
        case .dismissed: "Dismissed"
        case .proposed: ""
        }
    }

    private var systemImage: String {
        status == .dismissed ? "xmark.circle" : "checkmark.circle"
    }
}

// MARK: - Presence

/// "Writer is drafting the hook…" while a teammate works. A soft shimmer
/// sweeps the text; under Reduce Motion it gently fades instead.
struct TeammatePresence: View {
    let teammate: Teammate
    var activity = "drafting"
    var target: ContributionTarget?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var text: String {
        var text = "\(teammate.roleName) is \(activity)"
        if let target { text += " the \(target.label.lowercased())" }
        return text + "…"
    }

    var body: some View {
        HStack(spacing: Theme.Space.xs) {
            Image(systemName: teammate.systemImage)
                .accessibilityHidden(true)
            Text(text)
        }
        .font(Theme.Font.caption.weight(.medium))
        .foregroundStyle(teammate.tint)
        .modifier(PresenceMotion(reduceMotion: reduceMotion))
        .padding(.horizontal, Theme.Space.md)
        .padding(.vertical, Theme.Space.xs)
        .background(Capsule().fill(teammate.tint.opacity(Theme.Tint.labelFill)))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

/// The shimmer, or a plain fade under Reduce Motion. Both say "working",
/// neither moves anything across the screen when motion is reduced.
private struct PresenceMotion: ViewModifier {
    let reduceMotion: Bool
    @State private var phase = false

    func body(content: Content) -> some View {
        Group {
            if reduceMotion {
                content
                    .opacity(phase ? Theme.Motion.breatheFloor : 1)
                    .animation(.easeInOut(duration: Theme.Motion.breathe).repeatForever(), value: phase)
            } else {
                content
                    .overlay {
                        // A soft highlight that sweeps across the text.
                        // The band is one text-width wide and travels from
                        // fully off the leading edge to fully off the trailing.
                        LinearGradient(
                            colors: [.clear, Theme.Palette.text.opacity(Theme.Tint.shimmerHighlight), .clear],
                            startPoint: UnitPoint(x: phase ? 1 : -1, y: 0.5),
                            endPoint: UnitPoint(x: phase ? 2 : 0, y: 0.5)
                        )
                        .mask(content)
                        .blendMode(.plusLighter)
                        .allowsHitTesting(false)
                    }
                    .animation(.linear(duration: Theme.Motion.shimmer).repeatForever(autoreverses: false), value: phase)
            }
        }
        .onAppear { phase = true }
    }
}

// MARK: - Streaming text

/// Streamed text that appears a line at a time. Each finished line settles
/// in like ink (a touch soft, then sharp); the line still being written
/// waits until it's complete, so text never jitters mid-sentence.
struct StreamingText: View {
    let text: String
    /// When true, the last line shows even without ending punctuation.
    var isComplete = false
    var font: Font = Theme.Font.bodyLarge

    var body: some View {
        let lines = Self.lines(in: text, isComplete: isComplete)
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            // Lines only ever get appended, so their index is stable.
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                InkSettleLine(text: line, font: font)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lines.joined(separator: " "))
        .accessibilityAddTraits(isComplete ? [] : .updatesFrequently)
    }

    /// Splits text into finished lines: at line breaks, and after a
    /// sentence ends (. ! ? …) and the next one has started. The trailing
    /// piece counts only once `isComplete` is true.
    static func lines(in text: String, isComplete: Bool) -> [String] {
        var lines: [String] = []
        var current = ""
        var previous: Character?
        for character in text {
            let endsSentence = previous.map { ".!?…".contains($0) } ?? false
            if character == "\n" || (character.isWhitespace && endsSentence) {
                let line = current.trimmingCharacters(in: .whitespaces)
                if !line.isEmpty { lines.append(line) }
                current = ""
            } else {
                current.append(character)
            }
            previous = character
        }
        let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if isComplete, !tail.isEmpty { lines.append(tail) }
        return lines
    }
}

private struct InkSettleLine: View {
    let text: String
    let font: Font

    @State private var isSettled = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Theme.Palette.text)
            .fixedSize(horizontal: false, vertical: true)
            .opacity(isSettled ? 1 : 0)
            // Reduce Motion keeps only the fade: no blur, no movement.
            .blur(radius: isSettled || reduceMotion ? 0 : Theme.Size.inkBlur)
            .offset(y: isSettled || reduceMotion ? 0 : Theme.Space.xs)
            .onAppear {
                withAnimation(Theme.Motion.standard(reduceMotion: reduceMotion)) {
                    isSettled = true
                }
            }
    }
}

// MARK: - Unavailable

/// Shown instead of team actions when drafting can't run. Says why in plain
/// words, offers the one thing that might help, and lists what still works,
/// so the screen never looks broken or pretends.
struct TeamUnavailableView: View {
    let availability: TeamAvailability
    /// For `.modelNotReady`: check again (the model may have finished
    /// downloading). Nil hides the button.
    var onRetry: (() -> Void)?

    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            Image(systemName: "person.2.slash")
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            Text(title)
                .font(Theme.Font.h2)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text(availability.explanation)
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            StillWorksList()
            action
        }
        .cardSurface(padding: Theme.Space.lg)
    }

    private var title: String {
        switch availability {
        case .modelNotReady: "The team is almost ready"
        default: "The team is off on this iPhone"
        }
    }

    @ViewBuilder
    private var action: some View {
        switch availability {
        case .appleIntelligenceOff:
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
            .buttonStyle(SecondaryButtonStyle())
        case .modelNotReady:
            if let onRetry {
                Button("Check Again", action: onRetry)
                    .buttonStyle(SecondaryButtonStyle())
            }
        default:
            EmptyView()
        }
    }
}

/// What works without Apple Intelligence: everything that isn't drafting.
private struct StillWorksList: View {
    private let items = [
        "Your rooms, briefs, titles and shot lists",
        "Script Studio and the Teleprompter",
        "Pipeline and due-date reminders",
        "Channel Memory and Growth insights",
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text("Still works")
                .font(Theme.Font.eyebrow)
                .foregroundStyle(Theme.Palette.textMuted)
                .textCase(.uppercase)
            ForEach(items, id: \.self) { item in
                Label(item, systemImage: "checkmark")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.text)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Previews

#Preview("Contribution cards") {
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            ForEach(SampleData.contributions) { contribution in
                ContributionCard(contribution: contribution, isSample: true)
            }
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

#Preview("Presence") {
    VStack(alignment: .leading, spacing: Theme.Space.md) {
        ForEach(Teammate.allCases) { teammate in
            TeammatePresence(teammate: teammate, target: .script(.hook))
        }
    }
    .padding(Theme.Space.base)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

#Preview("Streaming from the mock team") {
    StreamingPreview()
        .preferredColorScheme(.dark)
}

#Preview("Unavailable") {
    ScrollView {
        VStack(spacing: Theme.Space.base) {
            TeamUnavailableView(availability: .appleIntelligenceOff)
            TeamUnavailableView(availability: .modelNotReady, onRetry: {})
            TeamUnavailableView(availability: .deviceNotEligible)
        }
        .padding(Theme.Space.base)
    }
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}

/// Streams a real MockTeamEngine draft into presence + StreamingText.
private struct StreamingPreview: View {
    @State private var partial: PartialDraft?
    @State private var isComplete = false

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.md) {
            if !isComplete {
                TeammatePresence(teammate: .writer, target: .script(.hook))
            }
            if let partial, let kind = partial.kind, let confidence = partial.confidence {
                InsightBadge(kind: kind, confidence: confidence)
            }
            StreamingText(text: partial?.body ?? "", isComplete: isComplete)
        }
        .cardSurface()
        .padding(Theme.Space.base)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.Palette.background)
        .task {
            let request = DraftRequest(teammate: .writer, roomID: "r1", target: .script(.hook))
            do {
                for try await event in MockTeamEngine(wordDelay: .milliseconds(120)).draft(request) {
                    switch event {
                    case .partial(let draft): partial = draft
                    case .completed: isComplete = true
                    }
                }
            } catch {
                // Cancelled when the preview goes away; nothing to show.
            }
        }
    }
}
