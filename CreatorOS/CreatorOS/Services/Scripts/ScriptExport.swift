//
//  ScriptExport.swift
//  CreatorOS
//
//  A script as plain text or Markdown, for Share and Copy. The title and
//  the sections that have writing, in order, and nothing else: no read
//  time, no completion marks, no app name.
//

import CoreTransferable
import Foundation
import UniformTypeIdentifiers

nonisolated enum ScriptExport {

    /// Title, then each section's name and text, separated by blank lines.
    static func plainText(_ script: Script) -> String {
        let parts = [title(script)] + script.readableSections.map { "\($0.section.title)\n\n\($0.text)" }
        return parts.joined(separator: "\n\n") + "\n"
    }

    /// "# Title", then "## Hook" and the text for each section.
    static func markdown(_ script: Script) -> String {
        let parts = ["# \(title(script))"] + script.readableSections.map { "## \($0.section.title)\n\n\($0.text)" }
        return parts.joined(separator: "\n\n") + "\n"
    }

    /// A file name from the title, without characters files can't have.
    static func fileName(_ script: Script, extension ext: String) -> String {
        let cleaned = title(script)
            .components(separatedBy: CharacterSet(charactersIn: "/\\:?%*|\"<>"))
            .joined(separator: "-")
        return "\(cleaned).\(ext)"
    }

    private static func title(_ script: Script) -> String {
        let trimmed = script.title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Script" : trimmed
    }
}

/// The Markdown export as a .md file, falling back to text for apps that
/// only take text.
nonisolated struct MarkdownScript: Transferable {
    let script: Script

    static let markdownType = UTType("net.daringfireball.markdown") ?? .plainText

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: markdownType) { file in
            Data(ScriptExport.markdown(file.script).utf8)
        }
        .suggestedFileName { ScriptExport.fileName($0.script, extension: "md") }
        ProxyRepresentation { ScriptExport.markdown($0.script) }
    }
}
