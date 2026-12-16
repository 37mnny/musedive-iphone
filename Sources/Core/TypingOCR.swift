import Foundation

extension TypingEvidence {
    struct PasteCheck {
        let confirmed: Bool
        let rows: Int
        let beforeCount: Int
        let afterCount: Int
        let distance: Int
        let needleLength: Int
        let tolerance: Int
    }

    static func visible(_ text: String, before: [TextBox], after: [TextBox],
                        beforeAt: Double, afterAt: Double, from a: ProbeLogic.Grid?, to b: ProbeLogic.Grid?) -> Bool {
        pasteCheck(text, before: before, after: after, beforeAt: beforeAt, afterAt: afterAt, from: a, to: b).confirmed
    }

    static func pasteCheck(_ text: String, before: [TextBox], after: [TextBox],
                           beforeAt: Double, afterAt: Double, from a: ProbeLogic.Grid?, to b: ProbeLogic.Grid?) -> PasteCheck {
        let needle = normalized(ScreenText.fold(text))
        let length = needle.count
        // One misread per 8 characters: a kanji of a long Japanese line is easily misread at the capture's 768 px, and
        // a shorter needle gets no tolerance at all.
        let tolerance = length / 8
        let rows = ScreenRules.changedRows(a, b, within: content)
        func result(_ confirmed: Bool, _ old: Int = 0, _ new: Int = 0, _ distance: Int = -1) -> PasteCheck {
            PasteCheck(confirmed: confirmed, rows: rows?.count ?? -1, beforeCount: old, afterCount: new,
                       distance: distance, needleLength: length, tolerance: tolerance)
        }
        // Short or emoji-heavy input could match unrelated lines. Comparable frames with no changed row mean nothing
        // was pasted; an OCR misread must not count.
        guard afterAt > beforeAt, length >= 4, length * 5 >= text.filter({ !$0.isWhitespace }).count * 3,
              rows?.isEmpty != true else { return result(false) }

        func matches(_ boxes: [TextBox]) -> (count: Int, distance: Int?) {
            let haystack = joinedLines(boxes.filter { box in
                guard content.contains(box.rect.midY) else { return false }
                guard let rows else { return true }
                return rows.contains { box.rect.minY <= $0.upperBound && box.rect.maxY >= $0.lowerBound }
            })
            let count = haystack.components(separatedBy: needle).count - 1
            return (count, count > 0 ? 0 : substringDistance(needle, in: haystack))
        }
        let old = matches(before)
        let new = matches(after)
        var confirmed = new.count > old.count
        if tolerance > 0, let previous = old.distance, let current = new.distance,
           previous > tolerance, current <= tolerance {
            confirmed = true
        }
        return result(confirmed, old.count, new.count, new.distance ?? -1)
    }

    /// Exact copies of the text anywhere in the content band, lines joined as pasteCheck joins them. A diagnostic only:
    /// it skips pasteCheck's changed-row and length rules, so short text also matches inside longer words.
    static func copies(_ text: String, in boxes: [TextBox]) -> Int {
        let needle = normalized(ScreenText.fold(text))
        guard !needle.isEmpty else { return 0 }
        let haystack = joinedLines(boxes.filter { content.contains($0.rect.midY) })
        return haystack.components(separatedBy: needle).count - 1
    }

    // From below the status bar to above the home indicator: chat fields sit just above the software keyboard,
    // or near the bottom when a hardware keyboard hides it.
    private static let content = 0.07...0.93

    private static func joinedLines(_ boxes: [TextBox]) -> String {
        var remaining = boxes.sorted { $0.rect.midY < $1.rect.midY }[...]
        var joined = ""
        while let first = remaining.first {
            // OCR splits a line into boxes with slightly different baselines.
            let line = remaining.prefix { $0.rect.midY <= first.rect.maxY }
            for box in line.sorted(by: { $0.rect.minX < $1.rect.minX }) { joined += box.text }
            remaining = remaining.dropFirst(line.count)
        }
        return normalized(joined)
    }

    /// Edits to find the needle anywhere in the haystack, its last two characters read exactly: a field's length
    /// limit cuts the end off a paste, which must not pass for a misread.
    private static func substringDistance(_ needle: String, in haystack: String) -> Int? {
        let length = needle.count
        guard length >= 2 else { return nil }
        guard !haystack.isEmpty else { return length }
        // Bound each OCR comparison without discarding possible earlier matches in the before frame.
        guard length <= 4096, haystack.count <= 500_000 / length else { return nil }
        let target = Array(needle)
        let (last, beforeLast) = (target[length - 1], target[length - 2])
        var row = Array(0...length)
        var best = length
        var previous: Character?
        // The needle without its last two characters, ending two characters back.
        var headTwoBack = length
        for character in haystack {
            if character == last, previous == beforeLast { best = min(best, headTwoBack) }
            headTwoBack = row[length - 2]
            // row[0] stays zero so a match may start anywhere without a prefix penalty.
            var diagonal = 0
            for j in 1...length {
                let above = row[j]
                row[j] = min(above + 1, row[j - 1] + 1, diagonal + (target[j - 1] == character ? 0 : 1))
                diagonal = above
            }
            previous = character
        }
        return best
    }

    private static func normalized(_ text: String) -> String {
        // Strip symbols before NFKC can expand them into ordinary letters.
        let letters = text.unicodeScalars.filter { $0.properties.generalCategory != .otherSymbol }
        let folded = String(letters).precomposedStringWithCompatibilityMapping
        return String(folded.unicodeScalars.filter {
            !$0.properties.isWhitespace && !$0.properties.isVariationSelector &&
            $0.properties.generalCategory != .format &&
            !$0.properties.isEmojiModifier && $0.value != 0x20E3
        })
    }
}
