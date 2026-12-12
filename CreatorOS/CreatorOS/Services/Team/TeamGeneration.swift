//
//  TeamGeneration.swift
//  CreatorOS
//
//  Where the Writer's and Researcher's requests run. Normally that's the
//  on-device model, sized by PromptBudget. Behind FeatureFlags (off), on
//  iOS 27+ they can run on Private Cloud Compute instead, with the fullest
//  prompt (more context, longer drafts), and fall back to the on-device
//  model when there's no network, the quota is used up, or the service is
//  down. Prompts, honesty checks and labels are the same either way.
//
//  Turning this on needs the paid Apple Developer Program, the App Store
//  Small Business Program and the Private Cloud Compute entitlement. See
//  FeatureFlags.privateCloudComputeBuildEnabled.
//

import Foundation
import FoundationModels

@available(iOS 26, *)
nonisolated enum TeamGeneration {

    /// Both switches on (build and Labs), and iOS 27 or later.
    static var isPrivateCloudEnabled: Bool {
        guard FeatureFlags.privateCloudComputeBuildEnabled,
              UserDefaults.standard.bool(forKey: FeatureFlags.privateCloudComputeKey) else { return false }
        if #available(iOS 27, *) { return true }
        return false
    }

    /// Streams one structured answer and returns it with the prompt it was
    /// built from (the source its evidence is checked against).
    static func generate<Content: Generable>(
        _ type: Content.Type,
        instructions: String,
        levels: Range<Int>,
        build: (Int) -> TeamPrompt,
        onPartial: (Content.PartiallyGenerated, TeamPrompt) -> Void
    ) async throws -> (content: Content, prompt: TeamPrompt) {
        if isPrivateCloudEnabled, #available(iOS 27, *) {
            do {
                return try await generateInPrivateCloud(
                    type, instructions: instructions, levels: levels, build: build, onPartial: onPartial
                )
            } catch is PrivateCloudComputeLanguageModel.Error {
                // Offline, out of quota or service down: the on-device
                // model takes over. Partials restart from the beginning.
            } catch PrivateCloudFallback.notReady {
                // Not set up or the prompt doesn't fit: same fallback.
            }
        }
        return try await generateOnDevice(
            type, instructions: instructions, levels: levels, build: build, onPartial: onPartial
        )
    }

    private static func generateOnDevice<Content: Generable>(
        _ type: Content.Type,
        instructions: String,
        levels: Range<Int>,
        build: (Int) -> TeamPrompt,
        onPartial: (Content.PartiallyGenerated, TeamPrompt) -> Void
    ) async throws -> (content: Content, prompt: TeamPrompt) {
        guard let built = try await PromptBudget.fittingPrompt(
            instructions: instructions,
            schema: Content.generationSchema,
            levels: levels,
            build: build
        ) else { throw TeamError.tooLong }
        let session = LanguageModelSession(instructions: instructions)
        let stream = session.streamResponse(to: built.prompt, generating: Content.self)
        for try await snapshot in stream {
            onPartial(snapshot.content, built)
        }
        return (try await stream.collect().content, built)
    }

    private enum PrivateCloudFallback: Error {
        case notReady
    }

    @available(iOS 27, *)
    private static func generateInPrivateCloud<Content: Generable>(
        _ type: Content.Type,
        instructions: String,
        levels: Range<Int>,
        build: (Int) -> TeamPrompt,
        onPartial: (Content.PartiallyGenerated, TeamPrompt) -> Void
    ) async throws -> (content: Content, prompt: TeamPrompt) {
        let model = PrivateCloudComputeLanguageModel()
        guard model.isAvailable, !model.quotaUsage.isLimitReached else { throw PrivateCloudFallback.notReady }

        // The fullest prompt (level 0), if it fits the larger window. The
        // estimate is the same deliberately high one PromptBudget uses.
        let built = build(levels.lowerBound)
        let contextSize = (try? await model.contextSize) ?? 0
        let estimate = (instructions.count + built.prompt.count) / 3 + PromptBudget.reservedForAnswer * 2
        guard estimate <= contextSize else { throw PrivateCloudFallback.notReady }

        let session = LanguageModelSession(model: model, instructions: instructions)
        let stream = session.streamResponse(to: built.prompt, generating: Content.self)
        for try await snapshot in stream {
            onPartial(snapshot.content, built)
        }
        return (try await stream.collect().content, built)
    }
}

// MARK: - Quota, for the Writer's panel

/// A quiet line about Private Cloud Compute usage, from the framework's
/// own quota status. It reports a state, never a count: the framework
/// doesn't give one, so neither does CreatorOS.
@MainActor
enum PrivateCloudUsage {

    /// Nil when Private Cloud Compute is off (always, until the build switch
    /// is turned on).
    static var summary: String? {
        guard #available(iOS 27, *), TeamGeneration.isPrivateCloudEnabled else { return nil }
        let quota = PrivateCloudComputeLanguageModel().quotaUsage
        let reset = quota.resetDate.map { " Resets \($0.formatted(.relative(presentation: .named)))." } ?? ""
        switch quota.status {
        case .belowLimit(let info):
            return info.isApproachingLimit
                ? "Private Cloud Compute: close to your usage limit.\(reset)"
                : "Private Cloud Compute: within your usage limit."
        case .limitReached:
            return "Private Cloud Compute: usage limit reached. Drafting on this iPhone instead.\(reset)"
        @unknown default:
            return nil
        }
    }
}
