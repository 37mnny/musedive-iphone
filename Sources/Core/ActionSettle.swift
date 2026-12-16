import Foundation

enum ActionSettle {
    enum Decision { case waiting, settled, capped }

    // Seconds to allow a delayed response on an otherwise still screen (quiet...cap).
    static let firstChange = 0.6
    // Seconds without a frame to end an animation (positive, shorter than firstChange).
    static let quiet = 0.25
    // Seconds to bound continuous motion (above firstChange, below the command timeout).
    static let cap = 2.5

    static func decision(action: Double, latest: Double, now: Double, verified: Bool = false) -> Decision {
        // A verified plan has already waited for a response. A new burst still needs to go quiet.
        let ready = verified || latest > action ? latest + quiet : action + firstChange
        return state(ready: ready, deadline: action + cap, now: now)
    }

    static func probe(action: Double, latest: Double, now: Double) -> Decision {
        let deadline = action + 0.5
        // Until a frame of the preceding move has arrived, a quiet screen only means the capture is late.
        guard latest > action else { return now >= deadline ? .capped : .waiting }
        // 0.12 s without a frame ends the move's picture (above one frame, below the 0.5 s probe budget).
        return state(ready: latest + 0.12, deadline: deadline, now: now)
    }

    private static func state(ready: Double, deadline: Double, now: Double) -> Decision {
        if ready <= now && ready < deadline { return .settled }
        return now >= deadline ? .capped : .waiting
    }

    /// Whether the page changed, leaving out the status bar and home bar (they change by themselves) and, while a
    /// banner may cover it, the strip down to `hiding`. nil when it cannot be told: the pictures do not compare, or
    /// they differ only by a caret-shaped strip while a caret was seen blinking. That strip may be the caret alone, or a
    /// thin letter deleted or a line break typed next to it.
    static func changed(_ before: ProbeLogic.Grid, _ after: ProbeLogic.Grid, except spots: [CGPoint],
                        hiding: Double = 0, caretBlinks: Bool = false) -> Bool? {
        let top = max(ScreenRules.contentRows.lowerBound, hiding) + ScreenRules.rowMargin
        let bottom = ScreenRules.contentRows.upperBound - ScreenRules.rowMargin
        let page = CGRect(x: 0, y: top, width: 1, height: bottom - top)
        guard let area = ScreenRules.changedArea(before, after, around: page, except: spots) else { return nil }
        if caretBlinks && ScreenMotion.isCaret(area) { return nil }
        return area.cells >= PointerMath.smallestMark
    }
}
