#if !LAB_PAD
import UIKit

extension PhoneController {
    /// nil once the paste shows on screen, else the error for Muse. `prior` is the screen before the hop, nil when
    /// Adv Pilot was already in front.
    func verifyPaste(_ text: String, prior: ScreenFeed.Snapshot?, before: ScreenFeed.Snapshot?, session: PilotSession,
                     cal: PointerCalibration, details: inout [String: Any]) async -> String? {
        let window = 2.5
        details["allowed_paste"] = false
        var deadline = session.clock.now + window
        let original = before?.texts.map { TextBox($0.text, $0.rect) } ?? []
        var stamp = before?.frameAt ?? 0
        var looks = 0
        var allowed = false
        var last: TypingEvidence.PasteCheck?
        var next = session.clock.now + 0.25
        while next < deadline && !Task.isCancelled {
            await session.clock.sleep(max(0, next - session.clock.now))
            let remaining = deadline - session.clock.now
            guard remaining > 0, !Task.isCancelled else { break }
            next = session.clock.now + 0.25
            guard let snap = await session.screen.captureSnapshot(includeImage: false, timeout: remaining),
                  snap.frameAt > stamp else { continue }
            stamp = snap.frameAt
            if !allowed, await tapAllowPasteIfPresent(in: snap, session: session, cal: cal) {
                allowed = true
                details["allowed_paste"] = true
                deadline = session.clock.now + window
                next = session.clock.now + 0.25
                continue
            }
            guard let before else { break }
            looks += 1
            let check = TypingEvidence.pasteCheck(text, before: original, after: snap.texts.map { TextBox($0.text, $0.rect) },
                                                  beforeAt: before.frameAt, afterAt: stamp, from: before.grid, to: snap.grid)
            last = check
            if check.confirmed { break }
        }
        let check = last ?? TypingEvidence.pasteCheck(text, before: [], after: [], beforeAt: 0, afterAt: 0, from: nil, to: nil)
        details["verify_looks"] = looks
        details["verify_rows"] = check.rows
        details["verify_distance"] = check.distance
        details["verify_needle_len"] = check.needleLength
        details["verify_tolerance"] = check.tolerance
        details["verify_counts"] = "\(check.beforeCount)/\(check.afterCount)"
        func copies(_ snap: ScreenFeed.Snapshot?) -> String {
            snap.map { String(TypingEvidence.copies(text, in: $0.texts.map { TextBox($0.text, $0.rect) })) } ?? "-"
        }
        details["verify_prior"] = "\(copies(prior))/\(copies(before))"
        return check.confirmed ? nil : TypingFailureNote.pasteUnconfirmed(copiesBefore: check.beforeCount)
    }

    func tapAllowPasteIfPresent(in snap: ScreenFeed.Snapshot, session: PilotSession, cal: PointerCalibration) async -> Bool {
        let targets: Set<String> = ["allow paste", "ペーストを許可"]
        guard let hit = snap.texts.first(where: { targets.contains(ScreenText.fold($0.text)) }) else {
            return false
        }
        let goal = CGPoint(x: hit.rect.midX * cal.screen.width, y: hit.rect.midY * cal.screen.height)
        do {
            try await tapPointRaw(goal, session: session, cal: cal)
            return true
        } catch {
            return false
        }
    }
}
#endif
