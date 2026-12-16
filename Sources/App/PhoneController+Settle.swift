#if !LAB_PAD
import Foundation

extension PhoneController {
    func actionResult(_ session: PilotSession, cal: PointerCalibration, before: ProbeLogic.Grid?,
                      fixed: Double? = nil, plan: RunReport? = nil, planSteps: Int = 1,
                      stoppedBy cause: RunReport.StopCause? = nil, fields: [String: Any] = [:]) async -> [String: Any] {
        let start = HostClock.seconds
        let screen = session.screen
        let planVerified = plan?.outcome == .verified
        if plan != nil { screen.want([]) }
        if let fixed {
            await session.clock.sleep(fixed)
        } else {
            await screen.waitForQuiet(after: start, verified: planVerified)
        }
        let end = HostClock.seconds
        timing.settle = (timing.settle ?? 0) + end - start
        let snap = await screen.captureSnapshot(includeImage: false)
        var payload = fields
        payload["texts"] = snap.map { formatTexts($0.texts, screenSize: cal.screen) } ?? []
        var settled = false
        if let snap {
            // Recheck after the snapshot: the page can move between the quiet check and the picture.
            let latest = screen.newestMotion
            if fixed != nil {
                settled = end - latest >= ActionSettle.quiet
            } else {
                settled = ActionSettle.decision(action: start, latest: latest, now: end, verified: planVerified) == .settled
            }
            if settled, let before, let after = snap.grid {
                // Moves end with the pointer parked at this corner, so that is where it is in both pictures. The tapped
                // spot stays in: a small control's own change shows there.
                let corner = CGPoint(x: cal.homeDown.x / cal.screen.width, y: cal.homeDown.y / cal.screen.height)
                timing.changed = ActionSettle.changed(before, after, except: [corner],
                                                      hiding: topHidden ? PhoneCommand.bannerBand : 0,
                                                      caretBlinks: screen.caretBlinks)
                payload["screen_changed"] = timing.changed
            }
        }
        timing.settled = settled
        payload["settled"] = settled
        guard let error = plan?.failureText(of: planSteps, stoppedBy: cause) else { return ["ok": true, "payload": payload] }
        return ["ok": false, "error": error, "payload": payload]
    }
}
#endif
