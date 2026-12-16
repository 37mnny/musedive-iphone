import Foundation

enum TypingReturn {
    enum Reason: String, Sendable {
        case text, keyboard
        case state, noGrid = "no_grid", home, search, band, textLost = "text_lost"
        case newText = "new_text", blankBand = "blank_band", fewKeys = "few_keys"
        case keysChanged = "keys_changed", noReturnKey = "no_return_key"
    }

    struct Verdict: Equatable, Sendable {
        let reason: Reason
        let band: Double?
        let anchors: Int
        let anchorsFound: Int
        let keys: Int
        let keysFound: Int
        var returned: Bool { reason == .text || reason == .keyboard }
    }

    // Keep below the clock and above the kana candidate bar at 0.575 on iPhone 14.
    private static let upperBand = 0.07...0.55
    // With a text match, allow a caret and a passing pointer (under 384 of 9600 cells).
    private static let maxBandChange = 0.04
    // Without text, keep to 0.01...0.03 for picture stability; a caret changes about 0.001.
    private static let maxBlankBandChange = 0.02
    // Allow OCR jitter but stay below half the spacing of adjacent kana keys.
    private static let placeTolerance: CGFloat = 0.025
    // Include a two-line paste suggestion (<0.03) but stop before the first key row (~0.06).
    private static let barDepth: CGFloat = 0.03
    // Require at least five matches even for row-wise QWERTY OCR; kana yields about fifteen.
    private static let minKeys = 5
    // A named key in the rightmost quarter (kana: 空白 or 改行, QWERTY: return), right of the kana column at 0.70, must
    // stay in place. A return label that changed and was read on either screen already fails as keys_changed.
    private static let returnKeyMinX: CGFloat = 0.75

    private static func isAnchor(_ line: TextBox) -> Bool {
        upperBand.contains(line.rect.midY) && line.text.count >= 2
    }

    private static func found(_ line: TextBox, in lines: [TextBox]) -> Bool {
        lines.contains {
            $0.text == line.text && abs($0.rect.midX - line.rect.midX) < placeTolerance &&
            abs($0.rect.midY - line.rect.midY) < placeTolerance
        }
    }

    static func check(_ original: [TextBox], _ current: [TextBox], before: ProbeLogic.Grid?, after: ProbeLogic.Grid?,
                      inBackground: Bool) -> Verdict {
        let original = original.filter { !AgentFace.isCaption($0.text) }
        let current = current.filter { !AgentFace.isCaption($0.text) }
        let band = before.flatMap { a in after.map { ScreenRules.changed(a, $0, band: upperBand) } }
        let anchors = original.filter(isAnchor)
        let anchorsFound = anchors.filter { found($0, in: current) }.count

        // A paste suggestion can replace the predictions. Exclude the same strip from both screens.
        let lower = original.filter { $0.rect.midY > upperBand.upperBound }
        let now = current.filter { $0.rect.midY > upperBand.upperBound }
        let barTop = (lower + now).map { $0.rect.midY }.min() ?? .infinity
        let keys = lower.filter { $0.rect.midY > barTop + barDepth }
        let currentKeys = now.filter { $0.rect.midY > barTop + barDepth }
        let matched = keys.filter { found($0, in: currentKeys) }

        func verdict(_ reason: Reason) -> Verdict {
            Verdict(reason: reason, band: band, anchors: anchors.count, anchorsFound: anchorsFound,
                    keys: keys.count, keysFound: matched.count)
        }
        guard inBackground else { return verdict(.state) }
        guard let band else { return verdict(.noGrid) }
        let system = ScreenText.hits(in: current, wanted: ScreenRules.systemLabels).hits
        guard !ScreenRules.isHomeScreen(system) else { return verdict(.home) }
        guard ScreenRules.spotlight(system) == .closed else { return verdict(.search) }
        if !anchors.isEmpty {
            guard band < maxBandChange else { return verdict(.band) }
            return verdict(anchorsFound > 0 ? .text : .textLost)
        }
        guard !current.contains(where: isAnchor) else { return verdict(.newText) }
        guard band < maxBlankBandChange else { return verdict(.blankBand) }
        guard matched.count >= minKeys else { return verdict(.fewKeys) }
        guard keys.allSatisfy({ $0.text.count == 1 || found($0, in: currentKeys) }),
              currentKeys.allSatisfy({ $0.text.count == 1 || found($0, in: keys) }) else { return verdict(.keysChanged) }
        guard matched.contains(where: { $0.text.count >= 2 && $0.rect.midX >= returnKeyMinX }) else {
            return verdict(.noReturnKey)
        }
        return verdict(.keyboard)
    }

    /// Only codes, counts and ratios leave the return check.
    static func diagnostics(strokes: Int, looks: Int, state: String, inputFailed: Bool, last: Verdict?) -> [String: Any] {
        var result: [String: Any] = [
            "return_strokes": strokes, "return_looks": looks, "return_state": state,
            "return_check": inputFailed ? "hid" : (last?.reason.rawValue ?? "no_frame"),
            "return_band": last?.band.map { String(format: "%.3f", $0) } ?? "-",
            "return_anchors": last.map { "\($0.anchorsFound)/\($0.anchors)" } ?? "-",
            "return_keys": last.map { "\($0.keysFound)/\($0.keys)" } ?? "-",
        ]
        if let last, last.returned && !inputFailed {
            result["return_check"] = "ok"
            result["return_basis"] = last.reason.rawValue
        }
        return result
    }
}
