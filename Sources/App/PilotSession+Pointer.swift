#if !LAB_PAD
import UIKit

extension PilotSession {
    /// The pointer went where it was sent: AssistiveTouch is on, whatever UIAccessibility reports. With a saved
    /// calibration a preparation never probes, so a passed click test and Muse's tracked taps also count.
    func notePointerSeen() {
        // Where iOS reports AssistiveTouch correctly, its report alone decides (a kept flag could go stale).
        guard !UIAccessibility.isAssistiveTouchRunning else { return }
        let defaults = UserDefaults.standard
        if !defaults.bool(forKey: SetupProgress.Key.pointerSeen) { defaults.set(true, forKey: SetupProgress.Key.pointerSeen) }
    }

    /// Whether the board's mouse shows on the screen at all. On an iPhone a mouse has a pointer only while
    /// AssistiveTouch is on, and with it off the board's moves change nothing: then the pointer adjustment cannot
    /// work, and the owner is told why at once instead of after every probe click has gone nowhere.
    /// An inconclusive probe lets calibration proceed without claiming the pointer was seen.
    func pointerShows() async -> Bool? {
        guard screen.isSharing else { return nil }
        screen.want(["adv pilot"])
        defer { screen.want([]) }
        guard let before = await screen.settled(quiet: 0.3, timeout: 1.5), let a = before.grid else { return nil }
        for step in ["home", "move 90 90 9", "move 90 90 9"] {
            do { try await link.send(step) } catch { return nil }
        }
        // A screen that does not change sends no new frame: none within the wait is a pointer that did not move.
        guard let after = await screen.reading(newerThan: before.frameAt, timeout: 1.5), let b = after.grid else { return false }
        // 0.0005 = a tenth of the pointer's picture (about 36 of 19,968 cells); reader noise stays at 0.
        return ScreenRules.changed(a, b, band: 0...1) >= 0.0005
    }
}
#endif
