import Foundation

enum FinishNotice {
    static let identifier = "advpilot.work.finished"
    static let thread = "advpilot.work"

    enum Permission: String { case allowed, denied, undecided }
    enum Channel: Equatable {
        case inApp(sound: Bool)
        case activityAlert(sound: Bool)
        case notification(sound: Bool)
        case tone, none
    }

    /// Muse's words when it said something after its last job: whether the job did what was asked (an App Store
    /// password stops a download whose last tap still worked) is in its words, not in the last command's result.
    static func text(ok: Bool, reply: String? = nil) -> (title: String, body: String) {
        if let message = message(reply) { return ("Muse", message) }
        return (AgentFace.resultCaption(ok: ok), ok ? String(localized: "Muse has finished") : String(localized: "Muse's operation stopped"))
    }

    // 140: about four lines of a notification banner; the Live Activity shows what fits.
    static let messageLength = 140

    /// The reply as one line: markdown marks and line breaks go, and a long one is cut.
    static func message(_ reply: String?) -> String? {
        guard let reply else { return nil }
        let lines = reply.split(whereSeparator: \.isNewline).map { raw -> String in
            var line = raw.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "__", with: "")
                .replacingOccurrences(of: "`", with: "").trimmingCharacters(in: .whitespaces)
            while line.first == "#" { line.removeFirst() }
            for bullet in ["- ", "* ", "・"] where line.hasPrefix(bullet) { line.removeFirst(bullet.count) }
            return line
        }
        let words = lines.joined(separator: " ").split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else { return nil }
        let line = words.joined(separator: " ")
        return line.count > messageLength ? String(line.prefix(messageLength - 1)) + "…" : line
    }

    static func channel(activity: Bool, permission: Permission, phase: TalkPhase, speaking: Bool,
                        screenBusy: Bool, foreground: Bool) -> Channel {
        // The owner is already giving the next instruction.
        guard WorkCue.maySound(during: phase) else { return .none }
        let sound = !speaking
        // A banner would land on a screen another job is reading.
        if screenBusy { return sound ? .tone : .none }
        if foreground { return .inApp(sound: sound) }
        if activity { return .activityAlert(sound: sound) }
        if permission == .allowed { return .notification(sound: sound) }
        return sound ? .tone : .none
    }

    /// The turn's own end may take the Live Activity alert path only over another app: in front, iOS may not show the
    /// alert at all.
    static func alertsAtTurnEnd(foreground: Bool, activity: Bool, speaking: Bool, screenBusy: Bool) -> Bool {
        !foreground && activity && !speaking && !screenBusy
    }

    static func showsToast(foreground: Bool, screenBusy: Bool, phase: TalkPhase) -> Bool {
        foreground && !screenBusy && WorkCue.maySound(during: phase)
    }

    // 0.35 s = the toast's slide-away (Theme.fade, 0.25 s) and one more frame.
    static let toastFadeSeconds = 0.35

    /// How long a job that reads the screen waits for the in-app toast to be gone.
    static func toastWait(foreground: Bool, resultUntil: Double?, now: Double) -> Double {
        guard foreground, let resultUntil, now < resultUntil + toastFadeSeconds else { return 0 }
        return clearWait(postedAgo: 0, removable: true)
    }

    /// Longest a banner may still be up: iOS shows a temporary banner for about 5 s (not yet measured on the device).
    static let bannerSeconds = 8.0

    /// A removed notification only needs to slide away and ReplayKit to capture a fresh frame; a Live Activity alert
    /// cannot be withdrawn, so only actions near the top need to wait it out.
    static func clearWait(postedAgo: Double?, removable: Bool, needsTop: Bool = true) -> Double {
        guard removable || needsTop, let postedAgo, postedAgo < bannerSeconds else { return 0 }
        return removable ? 0.6 : max(0.6, bannerSeconds - postedAgo)
    }
}
