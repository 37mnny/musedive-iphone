#if !LAB_PAD
import Foundation

extension PhoneController {
    func visibleTexts(_ items: [ScreenFeed.TextItem]) -> [ScreenFeed.TextItem] {
        items.filter { PhoneCommand.visible($0.rect, hidden: topHidden) }
    }

    func tap(_ session: PilotSession, cal: PointerCalibration, params: [String: Any], focus: Bool = false) async -> [String: Any] {
        let size = cal.screen
        var targetPoint: CGPoint?

        if let label = params["label"] as? String, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let wanted = ScreenText.fold(label)
            let index = max(0, (params["index"] as? NSNumber)?.intValue ?? 0)
            func matches(_ items: [ScreenFeed.TextItem]) -> [ScreenFeed.TextItem] {
                let exact = items.filter { ScreenText.fold($0.text) == wanted }
                return exact.isEmpty ? items.filter { ScreenText.fold($0.text).contains(wanted) } : exact
            }
            guard var snap = await session.screen.captureSnapshot(includeImage: false) else {
                return fail("could not read screen for label")
            }
            if topHidden, matches(snap.texts).contains(where: { !PhoneCommand.visible($0.rect, hidden: true) }) {
                // A match lies under the result banner's strip: wait for the banner, so that the same label is picked
                // as without one.
                await session.clock.sleep(FinishNotifier.shared.bannerWait)
                topHidden = false
                guard let fresh = await session.screen.captureSnapshot(includeImage: false) else {
                    return fail("could not read screen for label")
                }
                snap = fresh
            }
            let found = matches(visibleTexts(snap.texts))
            guard index < found.count else {
                return [
                    "ok": false,
                    "error": "label not found on screen: \(label)",
                ]
            }
            let r = found[index].rect
            targetPoint = CGPoint(x: r.midX * size.width, y: r.midY * size.height)
        } else if let xNum = params["x"] as? NSNumber, let yNum = params["y"] as? NSNumber {
            targetPoint = CGPoint(x: xNum.doubleValue, y: yNum.doubleValue)
        }

        guard let rawTarget = targetPoint else {
            return fail("phone.tap requires x and y, or label")
        }
        let goal = CGPoint(
            x: max(2, min(size.width - 2, rawTarget.x)),
            y: max(2, min(size.height - 2, rawTarget.y))
        )
        let doubleTap = (params["double"] as? Bool) ?? false
        let longPressMs = (params["long_press_ms"] as? NSNumber)?.intValue
        let waitS = (params["wait_s"] as? NSNumber).map { max(0.1, min(5.0, $0.doubleValue)) }
        let before = focus ? nil : await session.screen.heldGrid()

        do {
            try await session.link.send("reset")
            let confirmed = try await timedMove(to: goal, session: session, cal: cal)
            if let ms = longPressMs, ms >= 100 {
                let clamped = min(2000, ms)
                try await session.link.send("press_for \(clamped)")
                await session.clock.sleep(Double(clamped) / 1000.0 + 0.15)
            } else {
                try await session.link.send("click")
                if doubleTap {
                    await session.clock.sleep(0.1)
                    try await session.link.send("click")
                }
                // Moving right after a click can turn it into a drag.
                await session.clock.sleep(PlanExecutor.Tuning().tapGap)
            }
            try await session.link.send("home down")
            if !doubleTap && (longPressMs ?? 0) < 100 { lastTapPoint = goal }
            let fields: [String: Any] = [
                "tapped_x": Int(goal.x.rounded()), "tapped_y": Int(goal.y.rounded()),
                "confirmed_pointer": confirmed, "width": Int(size.width.rounded()), "height": Int(size.height.rounded())
            ]
            if focus {
                let start = HostClock.seconds
                await session.screen.waitForQuiet(after: start)
                timing.settle = HostClock.seconds - start
                return ["ok": true, "payload": fields]
            }
            return await actionResult(session, cal: cal, before: before, fixed: waitS, fields: fields)
        } catch {
            try? await session.link.send("reset")
            return fail("tap failed: \(error.localizedDescription)")
        }
    }

    private func timedMove(to goal: CGPoint, session: PilotSession, cal: PointerCalibration) async throws -> Bool {
        let start = HostClock.seconds
        timing.rounds = 0
        defer { timing.pointer = HostClock.seconds - start }
        return try await movePointer(to: goal, session: session, cal: cal)
    }
}
#endif
