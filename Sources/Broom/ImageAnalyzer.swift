import Foundation
import CoreGraphics
import Vision

/// One line of recognized text and where it sits (normalized 0…1, origin top-left).
struct TextLine: Sendable {
    var text: String
    var top: CGFloat
    var left: CGFloat
    var width: CGFloat
    var height: CGFloat
    var bottom: CGFloat { top + height }
}

/// What Broom could see in an image: recognized text and a few visual labels.
struct ImageContent: Sendable {
    var lines: [TextLine]
    var labels: [String]

    static let empty = ImageContent(lines: [], labels: [])

    /// Everything except the macOS menu bar, in reading order.
    var text: String { contentLines.map(\.text).joined(separator: "\n") }

    /// Lines without the menu bar (tiny text in the top strip: "Finder Файл Правка… Ср, 2 дек. 01:46").
    var contentLines: [TextLine] {
        lines.filter { !($0.top < 0.045 && $0.height < 0.03) }
    }

    /// The biggest text on screen plus same-size lines right next to it,
    /// e.g. "WHEN" / "IF NOT" / "NOW" -> "WHEN IF NOT NOW".
    var headline: String? {
        let candidates = contentLines.filter { line in
            line.text.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count >= 2
        }
        guard let maxHeight = candidates.map(\.height).max() else { return nil }
        // Only a real headline if it stands out: clearly bigger than typical (lower-median) text.
        let heights = candidates.map(\.height).sorted()
        let typical = heights[(heights.count - 1) / 2]
        guard candidates.count == 1 || maxHeight >= typical * 1.4 else { return nil }
        // Start from the biggest line (top-most on a tie)…
        guard let anchor = candidates
            .filter({ $0.height >= maxHeight * 0.95 })
            .min(by: { $0.top < $1.top }) else { return nil }

        func belongs(_ line: TextLine, nextTo neighbor: TextLine) -> Bool {
            let similarSize = abs(line.height - anchor.height) <= anchor.height * 0.35
            let gap = max(line.top - neighbor.bottom, neighbor.top - line.bottom)
            let overlaps = line.left < neighbor.left + neighbor.width && neighbor.left < line.left + line.width
            return similarSize && gap <= anchor.height * 1.2 && overlaps
        }

        // …then grow the block up and down with same-size lines stacked right next to it.
        var block = [anchor]
        var top = anchor, bottom = anchor
        for line in candidates.filter({ $0.top < anchor.top }).sorted(by: { $0.top > $1.top }) where block.count < 4 {
            if belongs(line, nextTo: top) { block.insert(line, at: 0); top = line }
        }
        for line in candidates.filter({ $0.top > anchor.top }).sorted(by: { $0.top < $1.top }) where block.count < 4 {
            if belongs(line, nextTo: bottom) { block.append(line); bottom = line }
        }
        return block.map(\.text).joined(separator: " ")
    }
}

enum ImageAnalyzer {
    /// Runs on-device OCR and image classification. Never leaves the Mac.
    static func analyze(_ url: URL) throws -> ImageContent {
        let handler = VNImageRequestHandler(url: url)

        let ocr = VNRecognizeTextRequest()
        ocr.recognitionLevel = .accurate
        ocr.usesLanguageCorrection = true
        ocr.recognitionLanguages = ["en-US", "ru-RU"]

        let classify = VNClassifyImageRequest()

        try handler.perform([ocr, classify])

        let lines: [TextLine] = (ocr.results ?? []).compactMap { observation in
            guard let string = observation.topCandidates(1).first?.string else { return nil }
            let box = observation.boundingBox // normalized, origin bottom-left
            return TextLine(text: string, top: 1 - box.maxY, left: box.minX, width: box.width, height: box.height)
        }
        .sorted { abs($0.top - $1.top) > 0.01 ? $0.top < $1.top : $0.left < $1.left }

        let labels = (classify.results ?? [])
            .filter { $0.confidence > 0.3 }
            .prefix(3)
            .map { $0.identifier.replacingOccurrences(of: "_", with: " ") }

        return ImageContent(lines: lines, labels: Array(labels))
    }
}
