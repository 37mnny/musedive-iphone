#if !LAB_PAD
import UIKit

extension PhoneController {
    func clearTypingField(_ session: PilotSession, settle: Double = 0.08) async throws {
        try await session.link.send("key cmd+a")
        await session.clock.sleep(0.08)
        try await session.link.send("key backspace")
        await session.clock.sleep(settle)
    }

    func clearFailure(_ details: [String: Any] = ["committed": false]) -> [String: Any] {
        typingFailure("clear", "Clearing the field failed before the text was sent. The field may be selected or empty.", details)
    }

    private func typingFailure(_ stage: String, _ message: String, _ details: [String: Any]) -> [String: Any] {
        var payload = details
        payload["stage"] = stage
        let noted = TypingFailureNote.message(message, payload)
        IntentTrace.note("phone.type failed " + String(noted.dropFirst(message.count)))
        return ["ok": false, "error": noted, "payload": payload]
    }

    func keyboardExtensionInsert(
        text: String, clear: Bool, enter: Bool, auto: Bool, refocus: Bool,
        session: PilotSession, cal: PointerCalibration
    ) async -> [String: Any] {
        var cycles = 0
        var usedGlobeMenu = false
        var enqueued = false
        var inputFailed = false
        let request = KeyboardTypeRequest(text: text, returnToPrevious: true)
        defer { session.keyboard.clear(id: request.id) }
        do {
            if clear {
                try await clearTypingField(session)
            }

            session.keyboard.enqueue(request)
            enqueued = true
            for _ in 0..<5 {
                if session.keyboard.isClaimed(id: request.id) { break }
                await session.clock.sleep(0.05)
            }

            // A 350ms gap keeps cycles within the iOS switcher HUD window.
            while !session.keyboard.isClaimed(id: request.id), cycles < 3 {
                try await session.link.send("key ctrl+space")
                cycles += 1
                for _ in 0..<7 {
                    if session.keyboard.isClaimed(id: request.id) { break }
                    await session.clock.sleep(0.05)
                }
            }

            // Ctrl+Space can skip third-party keyboards when a hardware keyboard is connected.
            if !session.keyboard.isClaimed(id: request.id) {
                usedGlobeMenu = true
                let globe = globeKey(cal)
                try await session.link.send("reset")
                _ = try await movePointer(to: globe, session: session, cal: cal)
                try await session.link.send("press_for 600")
                await session.clock.sleep(0.85)
                try await session.link.send("home down")
                await session.clock.sleep(0.25)

                if let menuSnap = await session.screen.captureSnapshot(includeImage: false),
                   let hit = KeyboardMenu.entry(in: menuSnap.texts.map { ($0.text, $0.rect) }) {
                    let target = CGPoint(x: hit.midX * cal.screen.width, y: hit.midY * cal.screen.height)
                    try await tapPointRaw(target, session: session, cal: cal)
                    for _ in 0..<40 {
                        if session.keyboard.isClaimed(id: request.id) { break }
                        await session.clock.sleep(0.05)
                    }
                } else {
                    try? await session.link.send("key esc")
                }
            }
        } catch {
            inputFailed = true
            try? await session.link.send("reset")
        }

        let withdrawn = enqueued && session.keyboard.withdrawUnclaimed(id: request.id)
        let claimed = session.keyboard.isClaimed(id: request.id)
        // Allow 6.5 s for extension scheduling, context updates and IPC. Shorter waits can miss a late ack.
        let ack = claimed ? await session.keyboard.waitForAck(id: request.id, timeout: 6.5) : nil
        var details: [String: Any] = [
            "method": "keyboard_ext", "app_switched": false, "committed": false,
            "cycles": cycles, "used_globe_menu": usedGlobeMenu, "claimed": claimed,
            "acked": ack != nil, "inserted": ack?.inserted as Any? ?? NSNull()
        ]
        if enter { details["enter_sent"] = false }
        guard ack?.confirmed(length: text.count) == true else {
            guard enqueued else { return clearFailure(details) }
            let stage = withdrawn ? (inputFailed ? "switch" : "claim")
                : ack?.inserted == false ? "claim" : ack == nil ? "ack" : "verify"
            if auto && TypingEvidence.canFallback(withdrawn: withdrawn, ack: ack) {
                var result = await clipboardHopPaste(text: text, clear: false, enter: enter,
                    refocus: refocus, fallbackFrom: "keyboard_ext", session: session, cal: cal)
                var payload = result["payload"] as? [String: Any] ?? [:]
                details["stage"] = stage
                payload["keyboard_ext"] = details
                payload["keyboard_bridge_running"] = session.keyboard.running
                payload["keyboard_bridge_status"] = session.keyboard.lastStatus
                payload["keyboard_ext_seen"] = session.keyboard.extensionSeen
                payload["keyboard_bridge_error"] = session.keyboard.lastError
                result["payload"] = payload
                return result
            }
            return typingFailure(stage, withdrawn && inputFailed
                ? "Sending the keyboard switch over Bluetooth HID failed before the \(AppName.display) keyboard picked up the text. Check the ESP32 board connection."
                : withdrawn
                ? "The \(AppName.display) keyboard did not pick up the text. Turn it on in Settings › Apps › \(AppName.display) › Keyboards: \(AppName.display) and Allow Full Access."
                : ack?.inserted == false ? "The \(AppName.display) keyboard skipped insertion before typing."
                : "keyboard_ext insertion unconfirmed. Check the field before retrying. No fallback attempted.", details)
        }

        details["committed"] = true
        details["length"] = text.count
        // Enter waits for the switch to end so that it does not land during it.
        details["keyboard_return"] = await switchBackKeyboard(session: session, cal: cal)
        if enter {
            details.removeValue(forKey: "enter_sent")
            do { try await session.link.send("key enter") }
            catch { return typingFailure("enter", "Text inserted but Enter failed", details) }
            details["enter_sent"] = true
            await session.clock.sleep(0.25)
        }
        let snap = await session.screen.captureSnapshot(includeImage: false)
        details["texts"] = snap.map { formatTexts($0.texts, screenSize: cal.screen) } ?? []
        return ["ok": true, "payload": details]
    }

    func clipboardHopPaste(
        text: String, clear: Bool, enter: Bool, refocus: Bool, fallbackFrom: String? = nil,
        session: PilotSession, cal: PointerCalibration
    ) async -> [String: Any] {
        var details: [String: Any] = [
            "method": "clipboard_hop", "committed": false, "returned_to_app": false,
            "pasteboard_changed": false, "refocused": false
        ]
        details["fallback_from"] = fallbackFrom
        if enter { details["enter_sent"] = false }
        var openInterrupted = false
        let startedActive = UIApplication.shared.applicationState == .active
        let original = startedActive ? nil : await session.screen.captureSnapshot(includeImage: false)
        if !startedActive {
            guard original != nil else {
                return typingFailure("foreground", "Original screen unavailable. App switch skipped.", details)
            }
            defer { session.screen.want([]) }
            let executor = PlanExecutor(
                hands: session.link, eyes: session.screen, clock: session.clock,
                calibration: cal, policy: SafetyPolicy(allowTyping: true)
            )
            var openTrace = [String]()
            let began = session.clock.now
            executor.trace = { line in
                openTrace.append(String(format: "%.1fs ", session.clock.now - began) + line)
                // The last lines say where it stopped; a wait that repeats one line must not push them out.
                if openTrace.count > 40 { openTrace.removeFirst() }
            }
            let report = await executor.run(PilotPlan(steps: [.open(names: AppName.spotlightNames)]), deadline: session.clock.now + 30)
            details["open_trace"] = openTrace
            openInterrupted = report.reason == .captureLost || report.reason == .inputFailed
            details["open_outcome"] = report.outcome.rawValue
            details["open_reason"] = report.reason.rawValue
            details["failed_step"] = report.failedStep as Any? ?? NSNull()
            let waitEnd = session.clock.now + 4
            while UIApplication.shared.applicationState != .active, session.clock.now < waitEnd {
                await session.clock.sleep(0.1)
            }
        }
        let active = UIApplication.shared.applicationState == .active
        if active {
            UIPasteboard.general.string = text
            details["pasteboard_changed"] = UIPasteboard.general.string == text
            await session.clock.sleep(0.15)
        }
        if !active && openInterrupted {
            return typingFailure("foreground", "Opening \(AppName.display) was interrupted. Return gesture skipped.", details)
        }
        let returned = startedActive ? active : await returnToPreviousApp(
            original: original, session: session, cal: cal, details: &details)
        details["returned_to_app"] = returned
        guard active else {
            return typingFailure("foreground", "clipboard_hop could not foreground \(AppName.display)", details)
        }
        guard details["pasteboard_changed"] as? Bool == true else {
            return typingFailure("copy", "clipboard_hop could not write the pasteboard", details)
        }
        guard returned else {
            return typingFailure("return", "Original app not confirmed. Paste skipped.", details)
        }

        var stage = "refocus"
        do {
            if clear, !startedActive, refocus, let point = lastTapPoint {
                try await tapPointRaw(point, session: session, cal: cal)
                details["refocused"] = true
                await session.clock.sleep(0.35)
            }
            if clear {
                stage = "clear"
                try await clearTypingField(session, settle: 0.1)
            }
            let before = await session.screen.captureSnapshot(includeImage: false)
            stage = "paste"
            try await session.link.send("key cmd+v")
            if let unconfirmed = await verifyPaste(text, prior: original, before: before, session: session, cal: cal,
                                                   details: &details) {
                return typingFailure("verify", unconfirmed, details)
            }
            details["committed"] = true
            details["length"] = text.count
            if enter {
                stage = "enter"
                details.removeValue(forKey: "enter_sent")
                try await session.link.send("key enter")
                details["enter_sent"] = true
                await session.clock.sleep(0.45)
            }
            let after = await session.screen.captureSnapshot(includeImage: false)
            details["texts"] = after.map { formatTexts($0.texts, screenSize: cal.screen) } ?? []
            return ["ok": true, "payload": details]
        } catch {
            try? await session.link.send("reset")
            if stage == "clear" { return clearFailure(details) }
            return typingFailure(stage, "clipboard_hop input failed", details)
        }
    }

    /// After the app's keyboard typed, it asks iOS for the next keyboard; iOS can ignore that request. Then the 🌐 key below
    /// the keyboard is tapped once, the way a person would switch. Returns how the keyboard left: "extension", "globe",
    /// or "stuck" when it is still up.
    func switchBackKeyboard(session: PilotSession, cal: PointerCalibration) async -> String {
        func left(since: Double) async -> Bool {
            // A cancelled task's sleeps return at once, so the loop would spin until the limit.
            while !Task.isCancelled {
                let now = Date().timeIntervalSince1970
                switch KeyboardSwitchBack.state(lastPoll: session.keyboard.lastPollAt, since: since, now: now) {
                case .gone: return true
                case .stuck: return false
                case .waiting: await session.clock.sleep(0.05)
                }
            }
            return false
        }
        if await left(since: Date().timeIntervalSince1970) { return "extension" }
        guard !Task.isCancelled else { return "stuck" }
        do {
            try await session.link.send("reset")
            _ = try await movePointer(to: globeKey(cal), session: session, cal: cal)
            // The move takes up to 2 s. A switch that came meanwhile puts the next keyboard's 🌐 under the pointer.
            guard KeyboardSwitchBack.shown(lastPoll: session.keyboard.lastPollAt, now: Date().timeIntervalSince1970) else {
                try await session.link.send("home down")
                return "extension"
            }
            try await session.link.send("click")
            await session.clock.sleep(0.2)
            try await session.link.send("home down")
        } catch {
            try? await session.link.send("reset")
            return "stuck"
        }
        return await left(since: Date().timeIntervalSince1970) ? "globe" : "stuck"
    }

    /// The 🌐 key iOS shows below every keyboard on iPhones without a Home button.
    func globeKey(_ cal: PointerCalibration) -> CGPoint {
        CGPoint(x: cal.screen.width * 0.095, y: cal.screen.height * 0.945)
    }

    func tapPointRaw(_ goal: CGPoint, session: PilotSession, cal: PointerCalibration) async throws {
        try await session.link.send("reset")
        _ = try await movePointer(to: goal, session: session, cal: cal)
        try await session.link.send("click")
        await session.clock.sleep(0.2)
        try await session.link.send("home down")
    }
}
#endif
