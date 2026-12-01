import Foundation
import FoundationModels

enum Slug {
    /// "Invoice #42 — Apple!" -> "invoice-42-apple". Keeps any script (Latin, Cyrillic…).
    static func make(_ raw: String, maxWords: Int = 6) -> String {
        let cleaned = raw
            .lowercased()
            .replacingOccurrences(of: "\"", with: "")
            .replacingOccurrences(of: "'", with: "")
        let words = cleaned
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        let slug = words.prefix(maxWords).joined(separator: "-")
        return String(slug.prefix(60)).trimmingCharacters(in: CharacterSet(charactersIn: "-"))
    }
}

enum Namer {
    enum Engine: String { case appleIntelligence = "Apple Intelligence", ocr = "OCR" }

    /// Whether Apple's on-device model can be used on this Mac right now.
    static var aiStatus: String {
        switch SystemLanguageModel.default.availability {
        case .available: return "Apple Intelligence"
        case .unavailable(.deviceNotEligible): return String(localized: "OCR mode (Mac not eligible for Apple Intelligence)")
        case .unavailable(.appleIntelligenceNotEnabled): return String(localized: "OCR mode (turn on Apple Intelligence for smarter names)")
        case .unavailable(.modelNotReady): return String(localized: "OCR mode (Apple model is still downloading)")
        case .unavailable: return String(localized: "OCR mode")
        }
    }

    static var aiAvailable: Bool { SystemLanguageModel.default.isAvailable }

    /// Returns a short descriptive slug for the image content, e.g. "slack-chat-design-review".
    static func slug(for content: ImageContent) async -> (slug: String, engine: Engine) {
        if aiAvailable, let ai = await aiSlug(for: content), !ai.isEmpty {
            return (ai, .appleIntelligence)
        }
        return (heuristicSlug(for: content), .ocr)
    }

    private static func aiSlug(for content: ImageContent) async -> String? {
        let session = LanguageModelSession(instructions: """
            You name screenshot files. You receive the text found in a screenshot and a few visual labels. \
            Reply with ONLY a short file name: 2 to 5 lowercase English words joined by hyphens that say \
            what the screenshot shows, for example: apple-icloud-invoice, slack-chat-with-anna, \
            python-keyerror-traceback, flight-booking-istanbul. No dates, no file extension, no quotes, no explanation.
            """)
        let text = content.text.isEmpty ? "(no text)" : String(content.text.prefix(1500))
        let prompt = """
            Biggest text (likely the title): \(content.headline ?? "(none)")

            Text in screenshot:
            \(text)

            Visual labels: \(content.labels.joined(separator: ", "))
            """
        do {
            let response = try await session.respond(
                to: prompt,
                options: GenerationOptions(temperature: 0.2, maximumResponseTokens: 30)
            )
            let firstLine = response.content.split(separator: "\n").first.map(String.init) ?? ""
            return Slug.make(firstLine)
        } catch {
            return nil
        }
    }

    /// Offline fallback: the biggest text on screen (a title or headline), then the first
    /// meaningful lines, then the top visual label.
    static func heuristicSlug(for content: ImageContent) -> String {
        if let headline = content.headline {
            let slug = Slug.make(headline)
            if !slug.isEmpty { return slug }
        }
        let lines = content.text
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
        let meaningful = lines.filter { line in
            let letters = line.unicodeScalars.filter { CharacterSet.letters.contains($0) }.count
            return letters >= 3 && line.count <= 80
        }
        // Take the first meaningful lines until we have at least two words ("Apple" + "Invoice").
        var picked: [String] = []
        for line in meaningful.prefix(3) {
            picked.append(line)
            if Slug.make(picked.joined(separator: " ")).split(separator: "-").count >= 2 { break }
        }
        let slug = Slug.make(picked.joined(separator: " "))
        if !slug.isEmpty { return slug }
        if let label = content.labels.first {
            return Slug.make(label)
        }
        return "screenshot"
    }
}
