//
//  ThumbnailCheck.swift
//  CreatorOS
//
//  Measures a thumbnail the creator picked from Photos, on device: Vision
//  finds the text, and code measures how tall it is and estimates its
//  contrast against what's behind it. Results are plain measured Facts:
//  numbers with how they were measured, never a score, a verdict, or a
//  claim about clicks. The image is never uploaded or saved.
//

import CoreGraphics
import Foundation
import ImageIO
import Vision

nonisolated struct ThumbnailMeasurement: Sendable {
    struct TextLine: Sendable {
        let text: String
        /// Height of the text's box as a fraction of the image's height.
        let heightFraction: Double
        /// Text against background, as a WCAG-style ratio (1 to 21). Nil
        /// when the text's pixels couldn't be told apart from the background.
        let contrastRatio: Double?
    }

    /// The image's own size, in pixels.
    let width: Int
    let height: Int
    /// Largest text first.
    let lines: [TextLine]

    var wordCount: Int {
        lines.reduce(0) { $0 + $1.text.split(whereSeparator: \.isWhitespace).count }
    }
}

nonisolated enum ThumbnailCheck {

    enum CheckError: LocalizedError {
        case unreadableImage

        var errorDescription: String? {
            "That image couldn't be read. Try another one from Photos."
        }
    }

    /// The longest side Vision looks at. Plenty for thumbnail text, and
    /// keeps memory small for big photos.
    private static let maxPixelSize = 1_920

    /// Runs off the main thread; Vision and pixel reading are synchronous.
    static func measure(imageData: Data) async throws -> ThumbnailMeasurement {
        try await Task.detached(priority: .userInitiated) {
            try measureNow(imageData: imageData)
        }.value
    }

    private static func measureNow(imageData: Data) throws -> ThumbnailMeasurement {
        guard
            let source = CGImageSourceCreateWithData(imageData as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ] as CFDictionary)
        else { throw CheckError.unreadableImage }

        let (width, height) = originalSize(source) ?? (image.width, image.height)
        let observations = try recognizeText(in: image)
        let pixels = PixelBuffer(image)

        let lines = observations.compactMap { observation -> ThumbnailMeasurement.TextLine? in
            guard let text = observation.topCandidates(1).first?.string,
                  !text.trimmingCharacters(in: .whitespaces).isEmpty
            else { return nil }
            let box = observation.boundingBox
            return ThumbnailMeasurement.TextLine(
                text: text,
                heightFraction: Double(box.height),
                contrastRatio: pixels.flatMap { contrastRatio(in: box, of: $0) }
            )
        }
        .sorted { $0.heightFraction > $1.heightFraction }

        return ThumbnailMeasurement(width: width, height: height, lines: lines)
    }

    private static func recognizeText(in image: CGImage) throws -> [VNRecognizedTextObservation] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        // Thumbnail text is often slang or names; read what's there.
        request.usesLanguageCorrection = false
        try VNImageRequestHandler(cgImage: image).perform([request])
        return request.results ?? []
    }

    /// The photo's real pixel size, upright.
    private static func originalSize(_ source: CGImageSource) -> (Int, Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let orientation = properties[kCGImagePropertyOrientation] as? UInt32 ?? 1
        // Orientations 5 to 8 are rotated a quarter turn.
        return orientation >= 5 ? (height, width) : (width, height)
    }

    // MARK: Contrast

    /// Splits the pixels inside the text's box into two groups by brightness
    /// (the text, and what's behind it) and compares their average relative
    /// luminance the way WCAG does. An estimate: outlines, shadows and
    /// gradients all land in one group or the other.
    static func contrastRatio(in box: CGRect, of pixels: PixelBuffer) -> Double? {
        let luminances = pixels.luminances(in: box)
        guard luminances.count >= 16 else { return nil }

        var low = luminances.min() ?? 0
        var high = luminances.max() ?? 1
        guard high - low > 0.01 else { return nil }
        var lowCount = 0
        var highCount = 0
        for _ in 0..<10 {
            var lowSum = 0.0, highSum = 0.0
            lowCount = 0
            highCount = 0
            let middle = (low + high) / 2
            for value in luminances {
                if value < middle { lowSum += value; lowCount += 1 } else { highSum += value; highCount += 1 }
            }
            guard lowCount > 0, highCount > 0 else { return nil }
            low = lowSum / Double(lowCount)
            high = highSum / Double(highCount)
        }
        // A group this small is noise, not text or background.
        let smaller = Double(min(lowCount, highCount)) / Double(luminances.count)
        guard smaller >= 0.03 else { return nil }
        return (high + 0.05) / (low + 0.05)
    }
}

/// An image's pixels as 8-bit sRGB, top row first.
nonisolated struct PixelBuffer: Sendable {
    let width: Int
    let height: Int
    private let bytes: [UInt8]

    /// The most pixels sampled per text box; enough for a stable average.
    private static let maxSamples = 6_000

    init?(_ image: CGImage) {
        let width = image.width
        let height = image.height
        var data = [UInt8](repeating: 0, count: width * height * 4)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let drawn = data.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height,
                bitsPerComponent: 8, bytesPerRow: width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.width = width
        self.height = height
        bytes = data
    }

    /// Relative luminance (WCAG) of pixels inside a Vision box, which is
    /// normalized with its origin at the bottom left.
    func luminances(in box: CGRect) -> [Double] {
        let minX = max(0, Int(box.minX * Double(width)))
        let maxX = min(width, Int(box.maxX * Double(width)))
        let minY = max(0, Int((1 - box.maxY) * Double(height)))
        let maxY = min(height, Int((1 - box.minY) * Double(height)))
        guard maxX > minX, maxY > minY else { return [] }
        let area = (maxX - minX) * (maxY - minY)
        let step = max(1, Int((Double(area) / Double(Self.maxSamples)).squareRoot().rounded(.up)))

        var values: [Double] = []
        values.reserveCapacity(min(area, Self.maxSamples * 2))
        for y in stride(from: minY, to: maxY, by: step) {
            for x in stride(from: minX, to: maxX, by: step) {
                let i = (y * width + x) * 4
                values.append(Self.relativeLuminance(r: bytes[i], g: bytes[i + 1], b: bytes[i + 2]))
            }
        }
        return values
    }

    static func relativeLuminance(r: UInt8, g: UInt8, b: UInt8) -> Double {
        func linear(_ value: UInt8) -> Double {
            let c = Double(value) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
    }
}

// MARK: - Plain Facts

extension ThumbnailMeasurement {

    /// WCAG's minimum contrast for large text, given as a reference point,
    /// not a pass or fail.
    static let largeTextReference = 3.0

    /// What was measured, as labeled Facts. Sizes come straight from Vision's
    /// boxes (High); contrast is estimated from pixel colors (Medium).
    var facts: [CoachInsight] {
        guard let largest = lines.first else {
            return [CoachInsight(
                id: "no-text", type: .fact, confidence: .medium,
                message: "Vision didn't find any text in this image.",
                evidence: "Read on this iPhone. Very stylized or tiny lettering can be missed."
            )]
        }
        var facts: [CoachInsight] = []

        let words = wordCount
        let quoted = lines.map(\.text).joined(separator: " / ")
        var wordMessage = "Vision read \(words) \(words == 1 ? "word" : "words"): “\(quoted)”."
        if words > PackagingTask.maxThumbnailWords {
            wordMessage += " The thumbnail brief allows at most \(PackagingTask.maxThumbnailWords)."
        }
        facts.append(CoachInsight(
            id: "words", type: .fact, confidence: .high,
            message: wordMessage,
            evidence: "Text recognized on this iPhone with Vision."
        ))

        facts.append(CoachInsight(
            id: "size-largest", type: .fact, confidence: .high,
            message: "The largest text, “\(largest.text)”, is \(percent(largest.heightFraction)) of the image's height (about \(pixels(largest.heightFraction)) of \(height) px).",
            evidence: "Measured from the height of the box Vision found around the text."
        ))
        if lines.count > 1, let smallest = lines.last {
            facts.append(CoachInsight(
                id: "size-smallest", type: .fact, confidence: .high,
                message: "The smallest text, “\(smallest.text)”, is \(percent(smallest.heightFraction)) of the image's height (about \(pixels(smallest.heightFraction))).",
                evidence: "Measured from the height of the box Vision found around the text."
            ))
        }

        for (index, line) in lines.prefix(3).enumerated() {
            let message: String
            if let ratio = line.contrastRatio {
                message = "“\(line.text)” measures about \(ratio.formatted(.number.precision(.fractionLength(1)))):1 contrast against what's behind it."
            } else {
                message = "The contrast of “\(line.text)” couldn't be measured: its pixels didn't separate cleanly from the background."
            }
            facts.append(CoachInsight(
                id: "contrast-\(index)", type: .fact, confidence: .medium,
                message: message,
                evidence: "Estimated from the pixel colors inside the text's box. For reference, WCAG asks for at least \(Self.largeTextReference.formatted()):1 for large text."
            ))
        }
        return facts
    }

    private func percent(_ fraction: Double) -> String {
        fraction.formatted(.percent.precision(.fractionLength(0)))
    }

    private func pixels(_ fraction: Double) -> String {
        "\(Int((fraction * Double(height)).rounded())) px"
    }
}
