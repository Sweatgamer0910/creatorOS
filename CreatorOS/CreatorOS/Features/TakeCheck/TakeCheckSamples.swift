//
//  TakeCheckSamples.swift
//  CreatorOS
//
//  Preview data for Take Check: a take of the first sample script that
//  skips a line, ad-libs once and pauses twice. Never shown as real data.
//

import Foundation

extension SampleData {
    nonisolated static let takes: [FilmingTake] = [
        FilmingTake(
            id: "take1", roomID: "r1", fileName: "take1.mov",
            duration: 27, createdAt: .now, source: .recorded, bestFor: [.hook]
        ),
    ]

    /// What the sample take said, with times. Reads the hook, pauses,
    /// ad-libs, reads the intro, skips the body's second sentence and
    /// pauses before the outro.
    nonisolated static let takeWords: [TimedWord] = {
        let spoken: [(String, TimeInterval)] = [
            ("Day 30. This is the graph that made me stop.", 0.4),
            ("Okay so real talk for a second.", 6.5),
            ("A month ago I promised a video every single day. Here's what actually happened.", 9.4),
            ("Week one felt easy.", 15.0),
            ("Would I do it again? Only with a backlog of scripts. Tell me what you'd try next.", 19.5),
        ]
        var words: [TimedWord] = []
        for (sentence, start) in spoken {
            var time = start
            for word in sentence.split(separator: " ") {
                words.append(TimedWord(text: String(word), start: time, end: time + 0.3))
                time += 0.36
            }
        }
        return words
    }()
}
