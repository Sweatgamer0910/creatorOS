//
//  MemoryInterviewOffer.swift
//  CreatorOS
//
//  The Channel Memory interview is offered as one row on Home, not as a
//  page of its own: while Channel Memory has nothing of the creator's own
//  and they haven't said "Not Now". Start opens the interview; "Not Now"
//  is one tap, and the interview is always in Settings › Channel Memory.
//
//  Also the sign-in sheet, as every screen presents it.
//

import SwiftUI

@MainActor
enum InterviewOffer {

    /// Sample notes (shown signed out) aren't the creator's own.
    private static let sampleIDs = Set(SampleData.channelMemory.map(\.id))

    static func shouldOffer(memory: [ChannelMemoryEntry], isDeclined: Bool) -> Bool {
        !isDeclined && memory.allSatisfy { sampleIDs.contains($0.id) }
    }
}

/// One line on Home: the offer, Start, and Not Now.
struct MemoryInterviewRow: View {
    let onStart: () -> Void
    let onDecline: () -> Void

    var body: some View {
        HomeNotice(systemImage: "brain") {
            Text("Teach your team your voice: five questions, about 3 minutes.")
                .lineLimit(3)
                .accessibilityLabel("Teach your team your voice. Five questions, about 3 minutes. Every teammate reads your answers before writing.")
        } actions: {
            Button("Start", action: onStart)
                .buttonStyle(.creatorQuiet)
                .fixedSize()
            Button(action: onDecline) {
                Image(systemName: "xmark")
                    .font(Theme.Font.caption.weight(.semibold))
                    .foregroundStyle(Theme.Palette.textMuted)
                    .frame(minWidth: Theme.Size.minTapTarget, minHeight: Theme.Size.minTapTarget)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Not Now")
            .accessibilityHint("The interview stays in Settings, Channel Memory")
        }
    }
}

extension View {
    /// The sign-in sheet. (The interview used to follow it as a full-screen
    /// page; it's a row on Home now.)
    func signInSheet(isPresented: Binding<Bool>) -> some View {
        sheet(isPresented: isPresented) {
            SignInView()
        }
    }
}

#Preview("Interview row") {
    VStack {
        MemoryInterviewRow(onStart: {}, onDecline: {})
        Spacer()
    }
    .padding(Theme.Space.base)
    .background(Theme.Palette.background)
    .preferredColorScheme(.dark)
}
