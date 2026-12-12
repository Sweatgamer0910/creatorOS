//
//  MemoryInterviewOffer.swift
//  CreatorOS
//
//  Presents the sign-in sheet and, the first time someone signs in with an
//  empty Channel Memory, offers the interview once. "Not Now" is one tap,
//  and the interview is always available again from Channel Memory.
//

import SwiftUI

private struct SignInWithMemoryOffer: ViewModifier {
    @Binding var isPresented: Bool

    /// Set only when the interview is actually shown, so a failed check
    /// (offline, or the backend route not live yet) tries again next time.
    @AppStorage("memoryInterviewOffered") private var hasOffered = false
    @State private var isShowingInterview = false

    func body(content: Content) -> some View {
        content
            .sheet(isPresented: $isPresented, onDismiss: offerIfNeeded) {
                SignInView()
            }
            .fullScreenCover(isPresented: $isShowingInterview) {
                MemoryInterviewView(api: AuthSession.shared.api)
            }
    }

    private func offerIfNeeded() {
        let session = AuthSession.shared
        guard session.isSignedIn, !hasOffered else { return }
        Task {
            // Only offer when memory is really empty. If it can't be read,
            // stay quiet rather than guess.
            guard let memory = try? await session.api.listMemory(), memory.isEmpty else { return }
            hasOffered = true
            isShowingInterview = true
        }
    }
}

extension View {
    /// The sign-in sheet, followed by a one-time Channel Memory interview
    /// offer for a new account.
    func signInSheet(isPresented: Binding<Bool>) -> some View {
        modifier(SignInWithMemoryOffer(isPresented: isPresented))
    }
}
