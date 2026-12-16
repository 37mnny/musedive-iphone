import XCTest

extension PilotUITests {
    /// Whether the board's moves reach the screen at all (debug autorun "pointer"; its result is in autorun.txt).
    func testPointerProbe() {
        launch(autorun: "pointer")
        _ = wait(25) { false }
    }

    /// Reads (never changes) the AssistiveTouch switch in Settings: the board's mouse moves nothing while it is off.
    func testReadAssistiveTouch() {
        let cell = openTouchSettings()
        note("assistivetouch cell: exists=\(cell.exists) value=\(String(describing: cell.value)) label=\(cell.label)")
        settings.terminate()
    }

    /// One AssistiveTouch custom action (ADVPILOT_AT_ACTION, default "Single-Tap"): prints what it is set to and
    /// whether Adv Pilot's shortcut is offered. Changes it only when ADVPILOT_AT_SET names the option to choose.
    func testAssistiveTouchAction() {
        let action = environment["ADVPILOT_AT_ACTION"] ?? "Single-Tap"
        let assistive = openTouchSettings()
        XCTAssertTrue(assistive.exists, "no AssistiveTouch row")
        assistive.tap()
        let row = settings.cells.containing(.staticText, identifier: action).firstMatch
        for _ in 0..<4 where !(row.exists && row.isHittable) { settings.swipeUp() }
        XCTAssertTrue(row.exists, "no \(action) row")
        note("\(action) before: \(rowTexts(row))")
        row.tap()
        _ = wait(1.5) { false }
        let selected = settings.descendants(matching: .any).matching(NSPredicate(format: "selected == true")).firstMatch
        note("selected: \(selected.exists ? "\(selected.elementType.rawValue):\(selected.label)" : "-")")
        // iOS groups the options (Shortcuts, System, …) on pages of their own.
        if let group = environment["ADVPILOT_AT_GROUP"] {
            let entry = settings.staticTexts[group].firstMatch
            for _ in 0..<6 where !(entry.exists && entry.isHittable) { settings.swipeUp() }
            XCTAssertTrue(entry.exists, "no group \(group)")
            entry.tap()
            _ = wait(1.5) { false }
        }
        if environment["ADVPILOT_AT_DUMP"] != nil {
            let texts = settings.staticTexts.allElementsBoundByIndex.prefix(80).compactMap { $0.exists ? $0.label : nil }
            note("texts: \(texts.joined(separator: " / "))")
            note("nav: \(settings.navigationBars.allElementsBoundByIndex.map { $0.identifier }.joined(separator: " / "))")
        }
        // The options are plain texts, not cells, on the group pages.
        let ours = settings.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ OR label CONTAINS %@", "アバター", "話しかける")).firstMatch
        for _ in 0..<3 where !(ours.exists && ours.isHittable) { settings.swipeUp() }
        note("offered: \(ours.exists ? ours.label : "(not found)")")
        guard let choice = environment["ADVPILOT_AT_SET"], !choice.isEmpty else {
            settings.terminate()
            return
        }
        let option = settings.staticTexts.matching(NSPredicate(format: "label == %@", choice)).firstMatch
        for _ in 0..<3 where !(option.exists && option.isHittable) { settings.swipeUp() }
        XCTAssertTrue(option.exists, "no option \(choice)")
        option.tap()
        _ = wait(1.5) { false }
        settings.navigationBars.buttons.firstMatch.tap()
        let after = settings.cells.containing(.staticText, identifier: action).firstMatch
        _ = after.waitForExistence(timeout: 5)
        note("\(action) after: \(rowTexts(after))")
        settings.terminate()
    }

    private func rowTexts(_ row: XCUIElement) -> String {
        row.staticTexts.allElementsBoundByIndex.compactMap { $0.exists ? $0.label : nil }.joined(separator: " | ")
    }

    private func openTouchSettings() -> XCUIElement {
        settingsToRoot()
        let accessibility = settings.staticTexts["Accessibility"].firstMatch
        for _ in 0..<6 where !(accessibility.exists && accessibility.isHittable) { settings.swipeUp() }
        accessibility.tap()
        let touch = settings.staticTexts["Touch"].firstMatch
        for _ in 0..<4 where !touch.isHittable { settings.swipeUp() }
        touch.tap()
        let cell = settings.cells.containing(.staticText, identifier: "AssistiveTouch").firstMatch
        _ = cell.waitForExistence(timeout: 5)
        return cell
    }

    /// Presses the AssistiveTouch button over Adv Pilot, as the owner does, and waits: whatever the button runs
    /// (a shortcut) runs while Adv Pilot is in front.
    func testPressAssistiveTouch() {
        app.activate()
        _ = waitForHome(15)
        let hosts = [springboard, XCUIApplication(bundleIdentifier: "com.apple.AssistiveTouch")]
        let named = NSPredicate(format: "label CONTAINS[c] %@ OR identifier CONTAINS[c] %@", "AssistiveTouch", "AssistiveTouch")
        guard let button = hosts.lazy.map({ $0.descendants(matching: .any).matching(named).firstMatch }).first(where: { $0.exists }) else {
            note("no AssistiveTouch button found")
            return
        }
        note("pressing: \(button.elementType.rawValue) \(button.label)")
        button.tap()
        _ = wait(Double(environment["ADVPILOT_WAIT"] ?? "20") ?? 20) { false }
        note("app state: \(app.state.rawValue) | bubble: \(talkText("bubble-status"))")
    }

    /// The one-button turn as a person takes it: "話しかける", the sharing sheet, the pointer adjustment, then
    /// listening. Someone (or the Mac's speaker) has to say something once it listens; the outcome is printed.
    func testTalkByButton() {
        app.launch()
        XCTAssertTrue(waitForHome(15))
        app.buttons["talk"].tap()
        acceptSharing()
        var last = ""
        let started = Date()
        let done = wait(180) {
            let now = self.talkText("talk-status")
            if now != last { last = now; self.note(String(format: "t=%.0f %@", Date().timeIntervalSince(started), now)) }
            return now.contains("答えました") || now.contains("できません") || now.contains("聞き取れません") || now.contains("返事がありません")
        }
        XCTAssertTrue(done, "the turn did not finish: \(last)")
    }

    /// The floating agent: "アバターを出す", the sharing sheet and the pointer adjustment, then home. The agent's
    /// window has to stay over the home screen; with ADVPILOT_PIP_TALK=1 its ▶ starts a turn there (someone, or the
    /// Mac's speaker, says something) and the outcome is read back in the app.
    func testAvatarBubble() {
        app.launch()
        XCTAssertTrue(waitForHome(15))
        for _ in 0..<4 where !app.buttons["bubble"].exists { app.swipeUp() }
        app.buttons["bubble"].tap()
        acceptSharing()
        var last = ""
        let started = Date()
        let floating = wait(120) {
            let now = self.text("bubble-status") + " | " + self.text("phase")
            if now != last {
                last = now
                self.note(String(format: "t=%.0f %@ | %@", Date().timeIntervalSince(started), now, self.text("note")))
            }
            return ((now.contains("浮かんで") || now.contains("移ると")) && now.contains("指示を待っています"))
                || now.contains("出せません") || now.contains("できませんでした") || now.contains("停止中")
        }
        XCTAssertTrue(floating && !last.contains("停止中"), "the agent is not ready to float: \(last)")
        XCUIDevice.shared.press(.home)
        _ = wait(3) { false }
        let pip = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] 'picture' OR identifier CONTAINS[c] 'pip' OR label CONTAINS[c] 'play' OR label CONTAINS[c] 'pause'"))
        note("over home: \(pip.allElementsBoundByIndex.prefix(10).compactMap { $0.exists ? "\($0.elementType.rawValue):\($0.identifier):\($0.label)" : nil }.joined(separator: " | "))")
        guard environment["ADVPILOT_PIP_TALK"] == "1" else { return }
        let window = springboard.otherElements.matching(NSPredicate(format: "identifier CONTAINS[c] 'pip' OR label CONTAINS[c] 'picture'")).firstMatch
        if window.exists { window.tap() }
        _ = wait(1) { false }
        let play = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Play", "再生"])).firstMatch
        note("play button: \(play.exists)")
        guard play.waitForExistence(timeout: 3) else { return }
        play.tap()
        note("pressed ▶ at t=\(Int(Date().timeIntervalSince(started)))")
        _ = wait(60) { false }
        app.activate()
        note("talk-status: \(talkText("talk-status")) | bubble: \(talkText("bubble-status"))")
    }

    /// Step by step through the Shortcuts app (exploration): prints only the buttons of the screen it is on.
    func testShortcutsExplore() {
        let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
        shortcuts.terminate()
        shortcuts.activate()
        _ = wait(3) { false }
        let steps = (environment["ADVPILOT_SC_STEPS"] ?? "").split(separator: "|").map(String.init)
        for step in steps {
            if step.hasPrefix("type:") {
                let field = shortcuts.searchFields.firstMatch.exists ? shortcuts.searchFields.firstMatch : shortcuts.textFields.firstMatch
                guard field.waitForExistence(timeout: 4) else { note("no field for \(step)"); break }
                field.tap()
                field.typeText(String(step.dropFirst(5)))
                note("typed: \(step)")
                _ = wait(1.5) { false }
                continue
            }
            if step.hasPrefix("rename:") {
                let field = shortcuts.textFields.firstMatch
                guard field.waitForExistence(timeout: 4) else { note("no field for \(step)"); break }
                let old = (field.value as? String) ?? ""
                field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count + 2) + String(step.dropFirst(7)) + "\n")
                note("renamed: \(old) -> \(step.dropFirst(7))")
                _ = wait(1.5) { false }
                continue
            }
            if step == "swipeup" { shortcuts.swipeUp(); _ = wait(1) { false }; continue }
            if step.hasPrefix("wait:"), let seconds = Double(step.dropFirst(5)) { _ = wait(seconds) { false }; continue }
            if let colon = step.firstIndex(of: ":"), ["text", "long", "left", "switch", "has"].contains(String(step[..<colon])) {
                let kind = String(step[..<colon]), label = String(step[step.index(after: colon)...])
                let any = shortcuts.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                let containing = shortcuts.buttons.matching(NSPredicate(format: "label CONTAINS %@", label)).firstMatch
                let target = kind == "text" ? shortcuts.staticTexts[label].firstMatch : kind == "switch" ? shortcuts.switches[label].firstMatch
                    : kind == "has" ? containing : any
                guard target.waitForExistence(timeout: 4) else { note("step not found: \(step)"); break }
                switch kind {
                case "long": target.press(forDuration: 1.2)
                case "left": target.swipeLeft()
                // A switch row's middle is its title; only the knob at the right end flips it.
                case "switch": target.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
                default: target.tap()
                }
                note("tapped: \(step)")
                _ = wait(1.5) { false }
                if kind == "switch" { note("switch now: \(target.value ?? "-")") }
                continue
            }
            let button = shortcuts.buttons[step].firstMatch
            let cell = shortcuts.cells.containing(.staticText, identifier: step).firstMatch
            let text = shortcuts.staticTexts[step].firstMatch
            if button.waitForExistence(timeout: 4) { button.tap() }
            else if cell.exists { cell.tap() }
            else if text.exists { text.tap() }
            else { note("step not found: \(step)"); break }
            note("tapped: \(step)")
            _ = wait(1.5) { false }
        }
        _ = wait(2) { false }
        let names = shortcuts.buttons.allElementsBoundByIndex.prefix(60).compactMap { button -> String? in
            guard button.exists, !button.label.isEmpty else { return nil }
            let value = (button.value as? String) ?? (button.isSelected ? "selected" : "")
            return value.isEmpty ? button.label : "\(button.label)=\(value)"
        }
        note("buttons: \(names.joined(separator: " / "))")
        let cells = shortcuts.cells.allElementsBoundByIndex.prefix(40).compactMap { $0.exists ? $0.label : nil }.filter { !$0.isEmpty }
        note("cells: \(cells.joined(separator: " / "))")
        if environment["ADVPILOT_SC_FIND"] != nil { _ = wait(4) { false } }
        if let find = environment["ADVPILOT_SC_FIND"] {
            let any = shortcuts.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", find))
            note("find \(find): \(any.count) — \(any.allElementsBoundByIndex.prefix(5).compactMap { $0.exists ? "\($0.elementType.rawValue):\($0.label) value=\(String(describing: $0.value)) selected=\($0.isSelected)" : nil }.joined(separator: " | "))")
        }
        let texts = shortcuts.staticTexts.allElementsBoundByIndex.prefix(30).compactMap { $0.exists ? $0.label : nil }
            .filter { !$0.isEmpty && (environment["ADVPILOT_SC_TEXTS"] != nil) }
        if !texts.isEmpty { note("texts: \(texts.joined(separator: " / "))") }
        let fields = (shortcuts.searchFields.allElementsBoundByIndex + shortcuts.textFields.allElementsBoundByIndex)
            .compactMap { $0.exists ? "\($0.label)|\($0.placeholderValue ?? "")" : nil }
        if !fields.isEmpty { note("fields: \(fields.joined(separator: " / "))") }
        let switches = shortcuts.switches.allElementsBoundByIndex.compactMap { $0.exists ? "\($0.label)=\($0.value ?? "")" : nil }
        if !switches.isEmpty { note("switches: \(switches.joined(separator: " / "))") }
        let navs = shortcuts.navigationBars.allElementsBoundByIndex.map { $0.identifier }
        note("nav: \(navs.joined(separator: " / "))")
    }
}
