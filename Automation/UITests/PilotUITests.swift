import XCTest

/// Device tests: the phone operates itself through the Cardputer while this runner only starts the app, accepts the
/// system's screen-sharing sheet and checks the outcome against what the system reports (not what the app claims).
/// Run through `Scripts/device.sh uitest PilotUITests/<test>`. The Cardputer must be on and paired.
final class PilotUITests: XCTestCase {
    let environment = ProcessInfo.processInfo.environment
    lazy var app = XCUIApplication(bundleIdentifier: environment["ADVPILOT_BUNDLE_ID"] ?? "")
    let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
    private let batteryPlan = "ADVPILOT 1; OPEN Settings | 設定; TAP Battery | バッテリー; SEE Low Power Mode | View All Battery Usage | 低電力モード | バッテリーの状態; END"

    override func setUp() {
        continueAfterFailure = false
        XCTAssertNotNil(environment["ADVPILOT_BUNDLE_ID"], "ADVPILOT_BUNDLE_ID is not set")
        // On a phone not yet linked to Muse the first launch opens the setup list over the home screen.
        app.launchArguments += ["-setup.seen", "YES"]
        // The checks read the app's Japanese text; English is the app's source language.
        app.launchArguments += ["-AppleLanguages", "(ja)"]
    }

    override func tearDown() {
        // Reading the status leaves the app as the owner left it.
        if !name.contains("testReadStatus") { app.terminate() }
    }

    func testPrepareAndClickTest() {
        launch(autorun: "prepare")
        XCTAssertTrue(wait(60) { self.text("note").contains("準備できました") }, "not prepared: \(text("note"))")
        app.buttons["details"].tap()
        let link = app.buttons["クリックテスト"]
        for _ in 0..<5 where !link.exists { app.swipeUp() }
        link.tap()
        app.buttons["click-test-run"].tap()
        XCTAssertTrue(wait(20) { self.text("click-test-note").contains("成功") }, "click test: \(text("click-test-note"))")
        note("click test: \(text("click-test-note"))")
    }

    func testBatteryFromSettingsRoot() {
        settingsToRoot()
        XCUIDevice.shared.press(.home)
        runAndExpectBattery()
    }

    func testBatteryFromDeepSettingsPage() {
        settingsToRoot()
        settings.staticTexts["General"].firstMatch.tap()
        settings.staticTexts["About"].firstMatch.tap()
        XCUIDevice.shared.press(.home)
        runAndExpectBattery()
    }

    /// Brings Adv Pilot to the front as it is (no relaunch) and prints its own status lines: for diagnosing what
    /// the owner sees, without changing anything.
    func testReadStatus() {
        app.activate()
        _ = waitForHome(10)
        for text in app.staticTexts.allElementsBoundByIndex.prefix(30) where text.exists {
            note("ui: \(text.identifier.isEmpty ? "-" : text.identifier) | \(text.label)")
        }
        for _ in 0..<3 where !app.staticTexts["note"].exists { app.swipeUp() }
        for id in ["phase", "note", "talk-status"] {
            let element = app.staticTexts[id].firstMatch
            note("ui: \(id) = \(element.exists ? element.label : "(not on screen)")")
        }
    }

    /// The path a person takes: the main button, the sharing sheet, the pointer adjustment, waiting, and "止める".
    func testWaitByButton() {
        app.launch()
        XCTAssertTrue(waitForHome(15))
        app.buttons["primary-action"].tap()
        acceptSharing()
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting: \(text("phase")) / \(text("note"))")
        app.buttons["primary-action"].tap()
        XCTAssertTrue(wait(10) { self.text("phase") == "停止中" }, "did not stop: \(text("phase"))")
    }

    /// "止める" and "準備して待機する" in one breath: what the first wait leaves behind (ending the capture, telling the
    /// relay) must be over before the second one starts, or it would take the second one's capture down with it.
    func testWaitAgainRightAfterStopping() {
        app.launch()
        XCTAssertTrue(waitForHome(15))
        app.buttons["primary-action"].tap()
        acceptSharing()
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting: \(text("phase")) / \(text("note"))")
        app.buttons["primary-action"].tap()
        app.buttons["primary-action"].tap()
        acceptSharing()
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting again: \(text("phase")) / \(text("note"))")
        _ = wait(6) { false }
        XCTAssertTrue(text("phase").contains("指示を待っています"), "the second wait did not last: \(text("phase")) / \(text("note"))")
        app.buttons["primary-action"].tap()
        XCTAssertTrue(wait(10) { self.text("phase") == "停止中" }, "did not stop: \(text("phase"))")
    }

    /// The "バッテリー画面を開く" button, with nothing prepared beforehand.
    func testBatteryByButton() {
        settingsToRoot()
        XCUIDevice.shared.press(.home)
        app.launch()
        XCTAssertTrue(waitForHome(15))
        app.buttons["details"].tap()
        let button = app.buttons["run-battery"]
        for _ in 0..<5 where !button.isHittable { app.swipeUp() }
        button.tap()
        acceptSharing()
        let reached = wait(120) { self.settings.state == .runningForeground && self.settings.navigationBars["Battery"].exists }
        _ = wait(8) { false }
        report()
        XCTAssertTrue(reached, "the Battery screen did not open")
        XCTAssertTrue(text("note").contains("できました"), "the app concluded: \(text("note"))")
    }

    /// Waiting for an instruction from the paired relay: the poll has to go through (no error line) and "止める" has to end it.
    func testWaitingAsksTheRelay() {
        launch(autorun: "wait")
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting: \(text("phase")) / \(text("note"))")
        _ = wait(6) { false }
        let problem = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "連携サービス:")).firstMatch
        note("relay: " + (problem.exists ? problem.label : "polling without errors"))
        XCTAssertFalse(problem.exists, "the relay could not be asked")
        app.buttons["primary-action"].tap()
        XCTAssertTrue(wait(10) { self.text("phase") == "停止中" }, "did not stop: \(text("phase"))")
    }

    /// Brings Adv Pilot into background-ready waiting mode and holds for ADVPILOT_HOLD_SECONDS (default 240 s)
    /// so external debug/Muse commands can drive the phone through Cardputer without relaunching.
    func testHoldWaiting() {
        launch(autorun: "wait", allowTyping: true)
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting: \(text("phase")) / \(text("note"))")
        note("READY_WAITING")
        let hold = Double(environment["ADVPILOT_HOLD_SECONDS"] ?? "") ?? 240
        _ = wait(hold) { false }
    }

    /// Verifies Adv Pilot imports the staged Muse pairing credentials and completes the live Noise XX link to Muse.
    func testCheckMuse() {
        launch(autorun: "wait", allowTyping: true)
        XCTAssertTrue(wait(60) { self.text("phase").contains("指示を待っています") }, "not waiting: \(text("phase")) / \(text("note"))")
        app.buttons["details"].tap()
        let connected = wait(25) {
            self.app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Muse に接続済み")).firstMatch.exists
        }
        let allTexts = app.staticTexts.allElementsBoundByIndex.map(\.label).filter { !$0.isEmpty }
        note("muse_connected=\(connected) texts=\(allTexts.prefix(12).joined(separator: " | "))")
        XCTAssertTrue(connected, "Muse did not connect: \(allTexts.prefix(12).joined(separator: " | "))")
    }

    /// Any plan: ADVPILOT_PLAN, then the app (ADVPILOT_EXPECT_APP, bundle id) and navigation title (ADVPILOT_EXPECT_TITLE)
    /// it must end on, and/or what the app must conclude (ADVPILOT_EXPECT_NOTE). The run is watched for
    /// ADVPILOT_SETTLE_SECONDS (default 60) and judged by where the phone is at the end, not by what it passed through:
    /// bringing the app back early would put it in front of the screen the plan is still working on.
    func testPlanFromEnvironment() throws {
        let plan = try XCTUnwrap(environment["ADVPILOT_PLAN"], "ADVPILOT_PLAN is not set")
        XCUIDevice.shared.press(.home)
        launch(autorun: "plan:" + plan, allowTyping: environment["ADVPILOT_ALLOW_TYPING"] == "1")
        let target = environment["ADVPILOT_EXPECT_APP"].map { XCUIApplication(bundleIdentifier: $0) }
        let title = environment["ADVPILOT_EXPECT_TITLE"]
        var last = ""
        let started = Date()
        _ = wait(Double(environment["ADVPILOT_SETTLE_SECONDS"] ?? "") ?? 60) {
            var now = "app=\(self.app.state.rawValue)" + (target.map { " target=\($0.state.rawValue)" } ?? "")
            if let target, target.state == .runningForeground { now += " title='\(target.navigationBars.firstMatch.identifier)'" }
            if now != last { last = now; self.note(String(format: "t=%.1f %@", Date().timeIntervalSince(started), now)) }
            return false
        }
        let ended = target.map { $0.state == .runningForeground && (title.map { $0 == target!.navigationBars.firstMatch.identifier } ?? true) }
        report()
        if let expected = environment["ADVPILOT_EXPECT_NOTE"] {
            XCTAssertTrue(text("note").contains(expected), "the app concluded: \(text("note"))")
        }
        if let ended { XCTAssertTrue(ended, "the plan did not end where expected") }
    }

    // MARK: Helpers

    private func runAndExpectBattery() {
        launch(autorun: "plan:" + batteryPlan)
        var last = ""
        let started = Date()
        let reached = wait(120) {
            // Which app is in front and which Settings page: the timeline a failed run is diagnosed from.
            var now = "app=\(self.app.state.rawValue) settings=\(self.settings.state.rawValue)"
            if self.settings.state == .runningForeground { now += " title='\(self.settings.navigationBars.firstMatch.identifier)'" }
            if now != last { last = now; self.note(String(format: "t=%.1f %@", Date().timeIntervalSince(started), now)) }
            return self.settings.state == .runningForeground && self.settings.navigationBars["Battery"].exists
        }
        if reached {
            // The plan still has its last check to make; bringing the app to the front now would interrupt it.
            _ = wait(8) { false }
            let known = ["Battery Health", "Low Power Mode", "Battery Percentage", "Power Mode", "Charging", "Battery Usage", "Last Charged", "Battery Level"]
            note("battery page shows: " + known.filter { self.settings.staticTexts[$0].exists }.joined(separator: ", "))
        }
        report()
        XCTAssertTrue(reached, "the Battery screen did not open")
    }

    /// Brings the app back and prints what it concluded (reason codes only).
    private func report() {
        app.activate()
        // The list may have been scrolled to reach a button; the status lines are at its top.
        for _ in 0..<4 where !app.staticTexts["note"].exists { app.swipeDown() }
        _ = wait(30) { self.finished }
        note("app says: \(text("note"))")
    }

    private var finished: Bool {
        let phase = text("phase")
        return phase == "停止中" || phase == "準備できました"
    }

    func launch(autorun: String, allowTyping: Bool = false) {
        app.launchEnvironment["ADVPILOT_AUTORUN"] = autorun
        if allowTyping { app.launchEnvironment["ADVPILOT_ALLOW_TYPING"] = "1" }
        app.launch()
        XCTAssertTrue(waitForHome(15))
        acceptSharing()
    }

    func acceptSharing() {
        let share = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Share Entire Screen", "画面全体を共有"])).firstMatch
        XCTAssertTrue(share.waitForExistence(timeout: 40), "the screen sharing sheet did not appear: \(text("phase")) / \(text("note"))")
        share.tap()
        // The sheet stays up after sharing has started; a tap outside closes it.
        let stop = springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Stop Sharing", "共有を停止"])).firstMatch
        _ = stop.waitForExistence(timeout: 5)
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.93)).tap()
    }

    func settingsToRoot() {
        settings.terminate()
        settings.launch()
        for _ in 0..<6 where !settings.navigationBars["Settings"].exists {
            let back = settings.navigationBars.buttons.firstMatch
            guard back.exists else { break }
            back.tap()
        }
        XCTAssertTrue(settings.navigationBars["Settings"].waitForExistence(timeout: 5), "Settings is not at its first page")
    }

    func waitForHome(_ t: TimeInterval = 15) -> Bool {
        app.buttons["primary-action"].waitForExistence(timeout: t)
    }

    func text(_ identifier: String) -> String {
        let element = app.staticTexts[identifier].firstMatch
        // The list builds its rows as they scroll in: a line further down may need a swipe to exist.
        for _ in 0..<3 where !element.exists { app.swipeUp() }
        return element.exists ? element.label : ""
    }

    func talkText(_ identifier: String) -> String {
        let element = app.staticTexts[identifier].firstMatch
        for _ in 0..<3 where !element.exists { app.swipeDown() }
        return element.exists ? element.label : ""
    }

    func wait(_ seconds: TimeInterval, _ condition: () -> Bool) -> Bool {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if condition() { return true }
            // Application state changes reach this process through its run loop; a plain sleep would never see them.
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return condition()
    }

    func note(_ line: String) { print("ADVPILOT-NOTE \(line)") }
}
