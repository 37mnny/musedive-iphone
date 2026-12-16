import Foundation

enum TypingEvidence {
    // Once insertText has run, stale or clipped context cannot prove that retrying is safe.
    static func inserted(_ text: String, before: String?, hasText: Bool, after: String?) -> Bool? {
        guard let prior = before ?? (hasText ? nil : ""), let after, !after.isEmpty,
              (prior + text).hasSuffix(after), !prior.hasSuffix(after) else { return nil }
        // 4 = shortest tail that counts on its own. Shorter tails could match an unsynced context by chance;
        // lowering it raises false confirmations.
        if after.count >= min(4, text.count) { return true }
        // Hosts that cut the context at a line or sentence show only the last part. It counts when the context was
        // read before inserting and the tail is that whole last part.
        return before != nil && after == lastPart(of: text) ? true : nil
    }

    static func lastPart(of text: String) -> String {
        let stops: Set<Character> = ["\n", "\r", "\r\n", "。", "．", ".", "!", "?", "！", "？"]
        guard let stop = text.lastIndex(where: { stops.contains($0) }) else { return text }
        return String(text[text.index(after: stop)...])
    }
}
