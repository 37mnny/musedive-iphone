import Foundation

// Kept out of AgentFace.swift: the widget extension builds that file alone, without ScreenText.
extension AgentFace {
    /// What the floating window says when its button is pressed from elsewhere (AgentBubble).
    static let busyNotice = "操作中です"
    static let needsAppNotice = "アプリを開いてね"

    /// Whether a line read off the screen is the floating window's caption or part of it. The window floats over every
    /// app, so its words say nothing about the app underneath. A line that only shares a word with a caption
    /// ("メールで送る") is the app's own text and still counts as such.
    static func isCaption(_ text: String) -> Bool {
        let read = letters(text)
        return read.count >= 2 && (captions.contains { $0.contains(read) } || results.contains(read))
    }

    // Everyday words ("できた", "きた"): a part of one is an app's own text, so only the whole caption counts.
    private static let results = [resultCaption(ok: true), resultCaption(ok: false)].map(letters)

    private static let captions: [String] = {
        let faces = TalkPhase.allCases.flatMap { phase in
            [true, false].flatMap { ready in
                [true, false].map { speaking in at(1, phase: phase, ready: ready, speaking: speaking, level: 0.5).caption }
            }
        }
        let others = [working.caption, busyNotice, needsAppNotice]
        return (faces + others).map(letters)
    }()

    // Symbols and spaces go, so a read that lost "⏸" or "✓" still lines up with the caption.
    private static func letters(_ text: String) -> String {
        String(String.UnicodeScalarView(ScreenText.fold(text).unicodeScalars.filter(CharacterSet.alphanumerics.contains)))
    }
}
