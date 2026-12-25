import Foundation
import FoundationModels

/// Writes what each app "did today" with the on-device model. Purely additive:
/// if the model is missing, slow, or silly, the hand-written line stays.
actor Storyteller {
    @Generable
    struct Written {
        @Guide(description: "What it did today, told to a two-year-old. Starts with a past-tense verb. Four to eight short everyday words. One concrete picture.")
        var did: String
    }

    private let url: URL
    private var book: [String: [String]]     // bundle id -> lines that passed, newest last

    init(url: URL) {
        self.url = url
        book = (try? JSONDecoder().decode([String: [String]].self, from: Data(contentsOf: url))) ?? [:]
    }

    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }
    static var status: String {
        switch SystemLanguageModel.default.availability {
        case .available: "Dockabye has its own lines for well-known apps. For the rest, the model built into macOS writes one on this Mac. Nothing is sent anywhere."
        case .unavailable(.appleIntelligenceNotEnabled): "Apple Intelligence is off, so apps Dockabye doesn’t know get one of its hand-written lines."
        case .unavailable(.modelNotReady): "The built-in model is still downloading. Hand-written lines until then."
        case .unavailable: "This Mac can’t run the built-in model, so apps Dockabye doesn’t know get one of its hand-written lines."
        }
    }

    /// Returns a fresh line, or nil to keep the current one.
    func line(id: String, name: String, category: String?) async -> String? {
        let old = book[id] ?? []
        let topic = category?.replacingOccurrences(of: "public.app-category.", with: "").replacingOccurrences(of: "-", with: " ")
        for attempt in 0..<3 {
            if Task.isCancelled { return nil }
            let s = LanguageModelSession(instructions: """
                You write one line of a bedtime picture book for a two-year-old. The characters are tired after a long day. \
                Say what one of them did today: one small, funny, physical thing a toddler can picture and act out. \
                It should be a playful clue to that character’s real job, and it must make plain sense on its own. Write whole, natural English, with every “a” and “the” in its place. \
                Never mention computers, sleep or beds, and never use the character’s name.
                Examples:
                Photos: kept every smile in a box
                Maps: knew the way to grandma’s house
                Notes: remembered the milk and the bananas
                Preview: held the pictures very, very still
                Weather: told the rain to stop, but it didn’t
                Slack: knocked on everybody’s door
                Figma: drew a very good square
                """)
            let avoid = old.suffix(3).map { "“\($0)”" }.joined(separator: ", ")
            let prompt = "Character: \(name)" + (topic.map { " (\($0))" } ?? "") + (avoid.isEmpty ? "" : "\nWrite something different from: \(avoid)")
            guard let r = try? await s.respond(to: prompt, generating: Written.self, options: GenerationOptions(temperature: 0.7 + 0.15 * Double(attempt))) else { continue }
            if let good = LineCheck.clean(r.content.did, appName: name), !old.contains(good) {
                book[id] = Array((old + [good]).suffix(8))
                save()
                return good
            }
        }
        return old.randomElement()
    }

    private func save() {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(book).write(to: url, options: .atomic)
    }
}
