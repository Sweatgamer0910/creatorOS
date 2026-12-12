//
//  PromptBudget.swift
//  CreatorOS
//
//  Fits one teammate request into the on-device context window. Prompts
//  are built at shrinking levels of context; each is counted with the
//  model's own tokenizer before sending, and the largest that fits wins.
//

import Foundation
import FoundationModels

/// A built prompt: what the teammate reads, and the whole prompt.
nonisolated struct TeamPrompt: Hashable, Sendable {
    /// The material the teammate works from. Evidence and numbers in its
    /// answer are checked against this (TeamHonesty).
    let context: String
    /// The context, then the one job.
    let prompt: String
}

@available(iOS 26, *)
nonisolated enum PromptBudget {
    /// Tokens kept free for the answer itself (a few short lines, plus the
    /// structured-output scaffolding around them).
    static let reservedForAnswer = 700
    /// Used when the OS can't report the real window.
    static let fallbackContextSize = 4_096

    /// The largest version of the prompt that fits, or nil if even the
    /// smallest doesn't.
    static func fittingPrompt(
        instructions: String,
        schema: GenerationSchema,
        levels: Range<Int>,
        build: (Int) -> TeamPrompt
    ) async throws -> TeamPrompt? {
        let model = SystemLanguageModel.default
        let contextSize = contextSize(of: model)
        let fixed = try await tokens(instructions: instructions, schema: schema, model: model)
        for level in levels {
            let built = build(level)
            let promptTokens = try await tokens(prompt: built.prompt, model: model)
            if fixed + promptTokens + reservedForAnswer <= contextSize {
                return built
            }
        }
        return nil
    }

    private static func contextSize(of model: SystemLanguageModel) -> Int {
        if #available(iOS 26.4, *) {
            return model.contextSize
        }
        return fallbackContextSize
    }

    private static func tokens(instructions: String, schema: GenerationSchema, model: SystemLanguageModel) async throws -> Int {
        if #available(iOS 26.4, *) {
            let instructionTokens = try await model.tokenCount(for: Instructions(instructions))
            let schemaTokens = try await model.tokenCount(for: schema)
            return instructionTokens + schemaTokens
        }
        // Older iOS can't count: estimate high and allow for the schema.
        return estimate(instructions) + 300
    }

    private static func tokens(prompt: String, model: SystemLanguageModel) async throws -> Int {
        if #available(iOS 26.4, *) {
            return try await model.tokenCount(for: Prompt(prompt))
        }
        return estimate(prompt)
    }

    /// About 3 characters a token: deliberately pessimistic, so an estimate
    /// never lets through a prompt that the real count would reject.
    private static func estimate(_ text: String) -> Int {
        Int((Double(text.count) / 3).rounded(.up))
    }
}
