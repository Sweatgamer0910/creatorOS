//
//  SharedContent.swift
//  ShareExtension
//
//  Reads what another app shared (a link, some text, or both) and turns it
//  into a starting title. YouTube, for example, shares the video link and
//  sometimes its title as text.
//

import LinkPresentation
import UIKit
import UniformTypeIdentifiers

struct SharedContent: Equatable {
    var link: URL?
    var text: String?

    /// Text left once any link inside it is taken out.
    var textWithoutLink: String? {
        guard var text else { return nil }
        if let link {
            text = text.replacingOccurrences(of: link.absoluteString, with: "")
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// The first guess at a title, before the link's own title arrives.
    var suggestedTitle: String {
        textWithoutLink.map(Self.firstLine) ?? ""
    }

    static func read(from items: [NSExtensionItem]) async -> SharedContent {
        var content = SharedContent()
        for item in items {
            for provider in item.attachments ?? [] {
                if content.link == nil, let url = await loadURL(from: provider) {
                    content.link = url
                } else if content.text == nil, let text = await loadText(from: provider) {
                    content.text = text
                }
            }
            if content.text == nil, let attributed = item.attributedContentText?.string, !attributed.isEmpty {
                content.text = attributed
            }
        }
        // Some apps share only text with the link inside it.
        if content.link == nil, let text = content.text {
            content.link = firstLink(in: text)
        }
        return content
    }

    /// The page's own title (for a YouTube link, the video title), or nil
    /// if it can't be fetched quickly.
    static func fetchTitle(for link: URL) async -> String? {
        guard link.scheme == "http" || link.scheme == "https" else { return nil }
        let provider = LPMetadataProvider()
        provider.timeout = 6
        guard let title = try? await provider.startFetchingMetadata(for: link).title else { return nil }
        return cleaned(title)
    }

    /// Drops the site name pages add to their titles ("… - YouTube").
    static func cleaned(_ title: String) -> String {
        var title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        for suffix in [" - YouTube", " – YouTube"] where title.hasSuffix(suffix) {
            title.removeLast(suffix.count)
        }
        return title
    }

    nonisolated private static func firstLine(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
    }

    private static func firstLink(in text: String) -> URL? {
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        let range = NSRange(text.startIndex..., in: text)
        return detector?.firstMatch(in: text, range: range)?.url
    }

    /// Uses the typed loader: apps often share a link as an archived NSURL,
    /// which the raw item loader returns as opaque bytes. The completion
    /// runs on a background queue, hence nonisolated and @Sendable.
    nonisolated private static func loadURL(from provider: NSItemProvider) async -> URL? {
        guard provider.canLoadObject(ofClass: URL.self) else { return nil }
        return await withCheckedContinuation { continuation in
            _ = provider.loadObject(ofClass: URL.self) { @Sendable url, _ in
                continuation.resume(returning: url)
            }
        }
    }

    private static func loadText(from provider: NSItemProvider) async -> String? {
        guard provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) else { return nil }
        let item = try? await provider.loadItem(forTypeIdentifier: UTType.plainText.identifier)
        if let text = item as? String { return text }
        if let data = item as? Data { return String(data: data, encoding: .utf8) }
        return nil
    }
}
