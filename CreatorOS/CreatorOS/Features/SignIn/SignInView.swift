//
//  SignInView.swift
//  CreatorOS
//
//  Native sign-in, shown as a sheet from the first run, Settings or the
//  "signed out" alert. Email and password are fully native, with password
//  AutoFill; Google and Discord run in the system's secure browser sheet
//  (Google blocks sign-in inside embedded web views). Field errors show
//  under their field after the first try; a server error shows in place,
//  is read by VoiceOver, and clears as soon as either field changes. The
//  working button says what it's doing ("Signing In…").
//

import AuthenticationServices
import SwiftUI

struct SignInView: View {
    @State private var model = SignInModel()
    @FocusState private var focus: Field?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.webAuthenticationSession) private var webAuthenticationSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    enum Field: Hashable {
        case email, password
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                form
                    .padding(Theme.Space.lg)
                    .animation(Theme.Motion.standard(reduceMotion: reduceMotion), value: model.errorMessage)
            }
            .scrollDismissesKeyboard(.interactively)
            .studioSheet(.full)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .disabled(model.isBusy)
                }
            }
            .interactiveDismissDisabled(model.isBusy)
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: Theme.Space.lg) {
            SignInHeader()
            SignInFields(model: model, focus: $focus, onSubmit: signInWithEmail)
            errorBanner
            actions
            SignInLinks(openURL: openURL)
        }
    }

    @ViewBuilder
    private var errorBanner: some View {
        if let message = model.errorMessage {
            // Something failed: no slide, the message fades in, in place,
            // and VoiceOver reads it.
            InlineError(message: message)
        }
    }

    private var actions: some View {
        VStack(spacing: Theme.Space.md) {
            Button(action: signInWithEmail) {
                ProgressLabel(title: "Sign In", busyTitle: "Signing In…", isLoading: model.inProgress == .email)
            }
            .buttonStyle(.creatorPrimary)

            Text("or")
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)

            if FeatureFlags.signInWithAppleBuildEnabled {
                AppleSignInButton(model: model) { dismiss() }
            }

            ForEach(SocialProvider.allCases) { provider in
                Button {
                    signIn(with: provider)
                } label: {
                    ProgressLabel(
                        title: "Continue with \(provider.name)",
                        busyTitle: "Waiting for \(provider.name)…",
                        isLoading: model.inProgress == .social(provider)
                    )
                }
                .buttonStyle(.creatorSecondary)
            }
        }
        .disabled(model.isBusy)
    }

    private func signInWithEmail() {
        focus = nil
        Task {
            if await model.signInWithEmail() {
                dismiss()
            } else if model.emailIssue != nil {
                focus = .email
            } else if model.passwordIssue != nil {
                focus = .password
            }
        }
    }

    private func signIn(with provider: SocialProvider) {
        focus = nil
        Task {
            let signedIn = await model.signIn(with: provider) { url, scheme in
                // Ephemeral: nothing from this sign-in lingers in Safari,
                // and iOS skips its "wants to use … to sign in" prompt.
                try await webAuthenticationSession.authenticate(
                    using: url, callbackURLScheme: scheme, preferredBrowserSession: .ephemeral
                )
            }
            if signedIn { dismiss() }
        }
    }
}

// MARK: - Pieces

private struct SignInHeader: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.sm) {
            Text("Sign in")
                .font(Theme.Font.display)
                .foregroundStyle(Theme.Palette.text)
                .accessibilityAddTraits(.isHeader)
            Text("Your ideas, scripts and pipeline, native on your iPhone.")
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.textMuted)
        }
    }
}

private struct SignInFields: View {
    @Bindable var model: SignInModel
    var focus: FocusState<SignInView.Field?>.Binding
    let onSubmit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.base) {
            LabeledField(title: "Email", issue: model.emailIssue) {
                TextField("you@example.com", text: $model.email)
                    .textContentType(.username)
                    .keyboardType(.emailAddress)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.next)
                    .focused(focus, equals: .email)
                    .onSubmit { focus.wrappedValue = .password }
                    .onChange(of: model.email) { model.fieldsChanged() }
            }
            LabeledField(title: "Password", issue: model.passwordIssue) {
                SecureField("Password", text: $model.password)
                    .textContentType(.password)
                    .submitLabel(.go)
                    .focused(focus, equals: .password)
                    .onSubmit(onSubmit)
                    .onChange(of: model.password) { model.fieldsChanged() }
            }
        }
        .cardSurface()
        .disabled(model.isBusy)
    }
}

/// A field with its label above and its validation message below, read
/// together by VoiceOver.
private struct LabeledField<Field: View>: View {
    let title: String
    let issue: String?
    @ViewBuilder let field: Field

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.xs) {
            Text(title)
                .font(Theme.Font.caption)
                .foregroundStyle(Theme.Palette.textMuted)
                .accessibilityHidden(true)
            field
                .font(Theme.Font.bodyLarge)
                .foregroundStyle(Theme.Palette.text)
                .frame(minHeight: Theme.Size.minTapTarget)
                .accessibilityLabel(title)
                .accessibilityHint(issue ?? "")
            if let issue {
                Label(issue, systemImage: "exclamationmark.circle")
                    .font(Theme.Font.caption)
                    .foregroundStyle(Theme.Palette.danger)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The button's title, or what's happening while it works, with a
/// spinner. The button keeps its size.
private struct ProgressLabel: View {
    let title: String
    let busyTitle: String
    let isLoading: Bool

    var body: some View {
        ZStack {
            Text(title).opacity(isLoading ? 0 : 1)
            if isLoading {
                HStack(spacing: Theme.Space.sm) {
                    ProgressView().tint(.primary)
                    Text(busyTitle)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isLoading ? busyTitle : title)
    }
}

private struct SignInLinks: View {
    let openURL: OpenURLAction

    var body: some View {
        // Account creation and password reset send emails and need the
        // web's flows; they open in Safari and come back here to sign in.
        HStack {
            Button("Forgot password?") { openURL(AppConfig.forgotPasswordURL) }
            Spacer()
            Button("Create an account") { openURL(AppConfig.signUpURL) }
        }
        .font(Theme.Font.body)
        .buttonStyle(.borderless)
        // Quiet: Sign In is the one amber action here.
        .foregroundStyle(Theme.Palette.textMuted)
        .frame(minHeight: Theme.Size.minTapTarget)
    }
}

/// Apple's own button, as App Review expects (guideline 4.8), as prominent
/// as the other ways to sign in. Shown only when
/// FeatureFlags.signInWithAppleBuildEnabled is on.
private struct AppleSignInButton: View {
    let model: SignInModel
    let onSignedIn: () -> Void

    var body: some View {
        SignInWithAppleButton(.continue) { request in
            model.prepare(request)
        } onCompletion: { result in
            Task {
                if await model.signInWithApple(result) { onSignedIn() }
            }
        }
        .signInWithAppleButtonStyle(.white)
        .frame(height: Theme.Size.minTapTarget)
        .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md))
    }
}

#Preview {
    SignInView()
        .preferredColorScheme(.dark)
}
