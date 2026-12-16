import Foundation

enum PhoneCommand {
    /// phone.open's error. Muse tends to ask for Apple's apps by their English name, which a Japanese iPhone does not
    /// show under the icon.
    static func openFailure(name: String, reason: RunReport.Reason) -> String {
        let text = "could not open \(name): \(reason.rawValue)"
        guard reason == .appNotFound, name.allSatisfy(\.isASCII) else { return text }
        return text + ". Use the name shown under the app's icon on this iPhone; Apple's own apps may carry a translated "
            + "name (メモ for Notes, 設定 for Settings)."
    }

    /// Heights (fractions) where enough of the pointer's picture lies inside the rows motion compares (0.01 is about a
    /// third of its height). Above or below, in the status bar or the home bar, only the arrival of frames shows it moved.
    static let pageRows = ScreenRules.contentRows.lowerBound + 0.01...ScreenRules.contentRows.upperBound - 0.01

    // Fraction of the screen covered by a notification, between the status bar and the first content rows (0...1).
    static let bannerBand = 0.19

    static func needsTop(_ command: String, params: [String: Any], height: Double) -> Bool {
        func inBand(_ key: String) -> Bool {
            guard let y = params[key] as? NSNumber else { return false }
            return height <= 0 || y.doubleValue < height * bannerBand
        }
        switch command {
        case "phone.tap": return inBand("y")
        case "phone.swipe": return params["direction"] == nil && (inBand("from_y") || inBand("to_y"))
        case "phone.back", "phone.open", "phone.home", "phone.type", "phone.run": return true
        default: return false
        }
    }

    static func visible(_ box: CGRect, hidden: Bool) -> Bool {
        !hidden || box.midY >= bannerBand
    }

    /// What phone.type should tap before typing: nil unless a label or a coordinate names a field.
    static func focus(_ params: [String: Any]) -> [String: Any]? {
        let label = (params["label"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !label.isEmpty || params["x"] is NSNumber || params["y"] is NSNumber else { return nil }
        return params.filter { ["x", "y", "label", "index"].contains($0.key) && !($0.value is NSNull) }
    }

    static func focusIsComplete(_ target: [String: Any]) -> Bool {
        let label = (target["label"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return !label.isEmpty || (target["x"] is NSNumber && target["y"] is NSNumber)
    }

    /// Seconds a command may wait for its turn: what is left of Muse's timeout after the longest run the command can
    /// take and 2 s for the result's way back, so that no command runs after Muse has given up on it. 1...20 s.
    static func queueLimit(timeout: Double?, command: String) -> Double {
        guard let timeout else { return 20 }
        // Longest run in seconds: pointer rounds, the settle cap (2.5) and OCR; home and open add their plan budgets
        // (20 and 35); typing can fall back to the app hop. phone.run shortens its plan to what is left instead.
        let longestRun: [String: Double] = ["phone.tap": 10, "phone.key": 4, "phone.swipe": 6, "phone.back": 6,
                                            "phone.screen": 12, "camera.capture": 4, "phone.type": 45,
                                            "phone.home": 23, "phone.open": 38, "phone.run": 60]
        return max(1, min(20, timeout - (longestRun[command] ?? 10) - 2))
    }

    /// The plan budget a command can still use. 10 s of its timeout stay for the final settle (2.5), OCR (3), a last
    /// look that starts just before the deadline (2.5) and the result's way back (2).
    static func planLimit(timeout: Double, elapsed: Double, cap: Double = 110) -> Double {
        max(5, min(cap, timeout - elapsed - 10))
    }
}

/// Owned by one capture stream's serial reader. A replacement stream starts empty even if timestamps repeat.
struct FrameCache<Value> {
    private var entry: (stamp: Double, value: Value)?

    mutating func store(_ value: Value, at stamp: Double) { entry = (stamp, value) }
    func value(at stamp: Double) -> Value? { entry?.stamp == stamp ? entry?.value : nil }
}
