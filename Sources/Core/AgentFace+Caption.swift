import Foundation

// Kept out of AgentFace.swift: the widget extension builds that file alone, without ScreenText.
extension AgentFace {
    /// What the floating window says when its button is pressed from elsewhere (AgentBubble).
    static var busyNotice: String { String(localized: "Working on it") }
    static var needsAppNotice: String { String(localized: "Go to the app") }

    /// Whether a line read off the screen is the floating window's caption or part of it. The window floats over every
    /// app, so its words say nothing about the app underneath.
    static func isCaption(_ text: String) -> Bool { shown.matches(text) }

    /// The captions in the language the window shows them in.
    static let shown: Captions = {
        let faces = TalkPhase.allCases.flatMap { phase in
            [true, false].flatMap { ready in
                [true, false].map { speaking in at(1, phase: phase, ready: ready, speaking: speaking, level: 0.5).caption }
            }
        }
        return Captions(lines: faces + [working.caption, busyNotice, needsAppNotice],
                        results: [resultCaption(ok: true), resultCaption(ok: false)])
    }()

    struct Captions {
        let lines: [String]
        /// Everyday words ("できた", "All set"): a part of one is an app's own text, so only the whole caption counts.
        let results: [String]

        /// Japanese has no spaces, so a read that shares any run of letters with a caption counts, while a line that
        /// only shares a word ("メールで送る") does not. Latin text goes by whole words: "Send" or "Open" is a button
        /// of the app underneath even though "Sending" holds it, and only two or more of a caption's words in a row count.
        func matches(_ text: String) -> Bool {
            let read = Self.letters(text)
            guard read.count >= 2 else { return false }
            if results.map(Self.letters).contains(read) { return true }
            guard text.contains(where: { $0.isASCII && $0.isLetter }) else {
                return lines.contains { Self.letters($0).contains(read) }
            }
            let words = Self.words(text)
            return lines.map(Self.words).contains { caption in
                caption == words || (words.count >= 2 && (0...max(0, caption.count - words.count)).contains {
                    caption.count >= words.count && Array(caption[$0..<$0 + words.count]) == words
                })
            }
        }

        // Symbols and spaces go, so a read that lost "⏸" or "✓" still lines up with the caption.
        private static func letters(_ text: String) -> String {
            String(String.UnicodeScalarView(ScreenText.fold(text).unicodeScalars.filter(CharacterSet.alphanumerics.contains)))
        }

        private static func words(_ text: String) -> [String] {
            ScreenText.fold(text).components(separatedBy: CharacterSet.alphanumerics.inverted).filter { !$0.isEmpty }
        }
    }
}
