//
//  SkeletonTests.swift
//  CreatorOSTests
//
//  Loading states (DESIGN.md rule 9): a skeleton only after 200 ms and only
//  when nothing is cached, and placeholder content that could never be
//  read as real.
//

import Foundation
import Testing
@testable import CreatorOS

@MainActor
@Suite("Skeletons: when they show, and what they hold")
struct SkeletonTests {

    @Test func aFastLoadShowsNothing() {
        #expect(!SkeletonPolicy.shows(isCached: false, elapsed: .milliseconds(150)))
        #expect(!SkeletonPolicy.shows(isCached: false, elapsed: .zero))
    }

    @Test func aSlowUncachedLoadShowsTheSkeletonAt200ms() {
        #expect(SkeletonPolicy.shows(isCached: false, elapsed: .milliseconds(200)))
        #expect(SkeletonPolicy.shows(isCached: false, elapsed: .seconds(2)))
    }

    @Test func aCachedLoadNeverShowsOneHoweverLongItTakes() {
        #expect(!SkeletonPolicy.shows(isCached: true, elapsed: .seconds(5)))
    }

    @Test func somethingInTheStoreCountsAsCached() {
        let store = LocalStore(owner: .account, location: .inMemory)
        store.saveLocal(SampleData.ideas[0], kind: .idea, id: SampleData.ideas[0].id, isNew: true)

        #expect(SkeletonPolicy.isCached([.idea], in: store))
        #expect(SkeletonPolicy.isCached([.memory, .idea], in: store))
    }

    @Test func noStoreMeansNothingIsCached() {
        // Previews and channel numbers: the delay alone decides.
        #expect(!SkeletonPolicy.isCached([.idea], in: nil))
        #expect(!SkeletonPolicy.isCached([], in: nil))
    }

    @Test func placeholdersHoldNoNumbersOrRealTitles() {
        let texts: [String] =
            SkeletonData.ideas.flatMap { [$0.title, $0.notes ?? ""] }
            + SkeletonData.scripts.map(\.title)
            + PipelineStatus.allCases.flatMap { SkeletonData.cards(in: $0, count: 3).map(\.title) }
            + SkeletonData.insights.map(\.message)
            + SkeletonData.memory.map(\.text)
            + [SkeletonData.shortLine, SkeletonData.line, SkeletonData.longLine]

        for text in texts {
            #expect(text.rangeOfCharacter(from: .decimalDigits) == nil, "\(text)")
        }
        let realTitles = Set(SampleData.ideas.map(\.title) + SampleData.scripts.map(\.title) + SampleData.pipeline.map(\.title))
        #expect(realTitles.isDisjoint(with: texts))
    }

    @Test func placeholderCardsAndInsightsStateNoFacts() {
        for status in PipelineStatus.allCases {
            for card in SkeletonData.cards(in: status, count: 3) {
                #expect(card.dueDate == nil && card.ideaId == nil && card.scriptId == nil)
            }
        }
        // No trend, so no chart can be drawn from made-up data.
        #expect(SkeletonData.insights.allSatisfy { $0.trendData == nil })
    }
}
