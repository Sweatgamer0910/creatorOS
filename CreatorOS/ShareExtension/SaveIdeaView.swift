//
//  SaveIdeaView.swift
//  ShareExtension
//
//  The "Save to CreatorOS" sheet: an editable title, the shared link, and
//  one Save action.
//

import SwiftUI

struct SaveIdeaView: View {
    @Bindable var model: SaveIdeaModel
    var onFinish: () -> Void
    var onCancel: () -> Void

    @FocusState private var isTitleFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                Group {
                    if model.phase == .unavailable {
                        UnavailableMessage()
                    } else {
                        form
                    }
                }
                .padding(Theme.Space.base)
            }
            .background(Theme.Palette.background)
            .navigationTitle("Save to CreatorOS")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
        }
        .sensoryFeedback(.success, trigger: model.phase == .saved)
        .onAppear { isTitleFocused = model.phase != .unavailable }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            VStack(alignment: .leading, spacing: Theme.Space.sm) {
                Text("Title")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                TextField("What's the video idea?", text: $model.title, axis: .vertical)
                    .font(Theme.Font.bodyLarge)
                    .foregroundStyle(Theme.Palette.text)
                    .lineLimit(1...4)
                    .focused($isTitleFocused)
                    .submitLabel(.done)
                    .padding(Theme.Space.md)
                    .frame(minHeight: Theme.Size.minTapTarget)
                    .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.Palette.surface))
                    .overlay(RoundedRectangle(cornerRadius: Theme.Radius.md).strokeBorder(Theme.Palette.border))
                    .accessibilityLabel("Idea title")

                if model.isFetchingTitle {
                    HStack(spacing: Theme.Space.sm) {
                        ProgressView()
                        Text("Getting the video's title…")
                    }
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.textMuted)
                    .transition(.opacity)
                }
            }

            if let link = model.content.link {
                Label {
                    Text(link.absoluteString)
                        .lineLimit(2)
                        .truncationMode(.middle)
                } icon: {
                    Image(systemName: "link")
                }
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Space.md)
                .background(RoundedRectangle(cornerRadius: Theme.Radius.md).fill(Theme.Palette.surface))
                .accessibilityLabel("Link: \(link.host() ?? link.absoluteString)")
            }

            if let message = model.errorMessage {
                Text(message)
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.danger)
            }

            Text("It goes to your Idea Lab the next time you open CreatorOS, and the link and text become the video's research notes. The Researcher reads the text; it never opens links.")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .animation(reduceMotion ? nil : Theme.Motion.snappy, value: model.isFetchingTitle)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        if model.phase == .unavailable {
            ToolbarItem(placement: .confirmationAction) {
                Button("Close") { onCancel() }
            }
        } else {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { onCancel() }
                    // Save is the one amber action; Cancel stays quiet.
                    .tint(Theme.Palette.text)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { save() }
                    .fontWeight(.semibold)
                    .disabled(!model.canSave)
            }
        }
    }

    private func save() {
        guard model.save() else { return }
        Task {
            // Let the success haptic land before the sheet goes away.
            try? await Task.sleep(for: .seconds(Theme.Motion.slow))
            onFinish()
        }
    }
}

/// Shown on device builds without the App Group (see IdeaInbox.swift).
private struct UnavailableMessage: View {
    var body: some View {
        VStack(spacing: Theme.Space.md) {
            Image(systemName: "tray.and.arrow.down")
                .font(Theme.Font.h1)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            Text("Not available on this iPhone yet")
                .font(Theme.Font.h3)
                .foregroundStyle(Theme.Palette.text)
            Text("Saving from the share sheet needs a later update to CreatorOS. For now, copy the link and paste it into Idea Lab.")
                .font(Theme.Font.body)
                .foregroundStyle(Theme.Palette.textMuted)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, Theme.Space.xl)
    }
}

#Preview("YouTube link") {
    let model = SaveIdeaModel(isInboxAvailable: true)
    model.show(SharedContent(
        link: URL(string: "https://youtu.be/dQw4w9WgXcQ"),
        text: "I tried posting every day for 30 days"
    ))
    return SaveIdeaView(model: model, onFinish: {}, onCancel: {})
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)
}

#Preview("Unavailable") {
    SaveIdeaView(model: SaveIdeaModel(isInboxAvailable: false), onFinish: {}, onCancel: {})
        .preferredColorScheme(.dark)
        .tint(Theme.Palette.accent)
}
