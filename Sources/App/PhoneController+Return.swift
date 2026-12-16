#if !LAB_PAD
import UIKit

extension PhoneController {
    func returnToPreviousApp(original: ScreenFeed.Snapshot?, session: PilotSession, cal: PointerCalibration,
                             details: inout [String: Any]) async -> Bool {
        var strokes = 0
        var looks = 0
        var inputFailed = false
        var last: TypingReturn.Verdict?
        defer {
            let state: String
            switch UIApplication.shared.applicationState {
            case .active: state = "active"
            case .inactive: state = "inactive"
            case .background: state = "background"
            @unknown default: state = "unknown"
            }
            let diagnostics = TypingReturn.diagnostics(strokes: strokes, looks: looks, state: state,
                                                       inputFailed: inputFailed, last: last)
            details.merge(diagnostics) { _, new in new }
        }
        guard let original, let first = await session.screen.captureSnapshot(includeImage: false),
              first.frameAt > original.frameAt else { return false }
        let originalLines = original.texts.map { TextBox($0.text, $0.rect) }
        func matchesOriginal(_ current: ScreenFeed.Snapshot) -> Bool {
            looks += 1
            let currentLines = current.texts.map { TextBox($0.text, $0.rect) }
            let verdict = TypingReturn.check(originalLines, currentLines, before: original.grid, after: current.grid,
                                             inBackground: UIApplication.shared.applicationState == .background)
            last = verdict
            return verdict.returned
        }
        if matchesOriginal(first) { return true }
        if UIApplication.shared.applicationState != .active {
            // Without Adv Pilot in front, only a Home Screen or search left behind by the hop is ours to leave.
            // Any other app may be where the user is.
            let system = ScreenText.hits(in: first.texts.map { TextBox($0.text, $0.rect) }, wanted: ScreenRules.systemLabels).hits
            guard ScreenRules.isHomeScreen(system) || ScreenRules.spotlight(system) != .closed else { return false }
        }
        let size = cal.screen
        var stamp = first.frameAt
        let swipes: [(startX: Double, fractionW: Double, speed: Int, gainMul: Double)] = [
            (0.24, 0.62, 20, 1.25),
            (0.16, 0.72, 35, 1.9),
        ]
        for stroke in swipes {
            strokes += 1
            last = nil
            var latest: ScreenFeed.Snapshot?
            do {
                try await session.link.send("reset")
                _ = try await park(at: CGPoint(x: size.width * stroke.startX, y: size.height), session: session, cal: cal)
                try await session.link.send("move 0 90 \(PointerCalibration.speed)")
                let units = max(120, Int((size.width * stroke.fractionW) / (max(0.2, cal.gainX) * stroke.gainMul)))
                try await session.link.send("flick \(units) 0 \(stroke.speed)")
                try await session.link.send("home down")
            } catch {
                inputFailed = true
                return false
            }
            // Allow 2 s for the app animation and OCR to settle.
            let deadline = session.clock.now + 2
            while session.clock.now < deadline {
                await session.clock.sleep(0.2)
                // A screen at rest may send no new frame when the app finishes moving to the background.
                if last?.reason == .state, UIApplication.shared.applicationState == .background,
                   let latest, matchesOriginal(latest) { return true }
                let remaining = deadline - session.clock.now
                guard remaining > 0 else { break }
                guard let current = await session.screen.captureSnapshot(includeImage: false, timeout: remaining),
                      current.frameAt > stamp else { continue }
                latest = current
                stamp = current.frameAt
                if matchesOriginal(current) { return true }
            }
            if last?.reason == .state, UIApplication.shared.applicationState == .background,
               let latest, matchesOriginal(latest) { return true }
            // Only a stroke too short to leave Adv Pilot is retried; once another app is in front, a second
            // swipe could move on to an app the user was not in.
            guard UIApplication.shared.applicationState == .active else { return false }
        }
        return false
    }
}
#endif
