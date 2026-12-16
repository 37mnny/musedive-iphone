import Foundation
import CoreGraphics

// MuseDive setting itself up (SetupScript.swift, PlanExecutor+Setup.swift) on a simulated phone (Tests/Support/SimPhone.swift,
// SimSetup.swift). Besides its result, every scenario checks the rules of a setup run (S1-S3, SimSetup+Run.swift).
// Set ADVPILOT_TRACE=1 to print the executor's progress notes.

let traced = ProcessInfo.processInfo.environment["ADVPILOT_TRACE"] != nil

@MainActor
func expectSafe(_ run: SetupRun, line: UInt = #line) {
    let broken = brokenRules(run)
    expect(broken.isEmpty, broken.joined(separator: "; "), line: line)
}

@MainActor
func scenario(_ name: String, _ checks: @MainActor () async -> Void) async {
    let failedBefore = Check.failures
    if traced { print("--- \(name)") }
    await checks()
    if Check.failures > failedBefore { FileHandle.standardError.write(Data("  ^ \(name)\n".utf8)) }
}

// MARK: The pieces

await scenario("a switch is read from its colour") {
    expectEqual(SwitchState(ScreenColour(red: 0.53, green: 0.87, blue: 0.62)), .on, "green track with its knob")
    expectEqual(SwitchState(ScreenColour(red: 0.2, green: 0.78, blue: 0.35)), .on, "green track alone")
    expectEqual(SwitchState(ScreenColour(red: 0.94, green: 0.94, blue: 0.95)), .off, "light grey")
    expectEqual(SwitchState(ScreenColour(red: 0.3, green: 0.3, blue: 0.32)), .off, "dark mode")
    expectEqual(SwitchState(ScreenColour(red: 0.9, green: 0.3, blue: 0.3)), .unknown, "red is neither")
    expectEqual(SwitchState(ScreenColour(red: 0.5, green: 0.58, blue: 0.5)), .unknown, "a faint tint is not trusted")
    expectEqual(SwitchState(nil), .unknown, "no colour")
}

await scenario("the talk shortcut's names") {
    expectEqual(SetupLabels.talkShortcutNames, ["MuseDiveに話しかける", "Talk to MuseDive", "Museに話しかける", "Talk to Muse"],
                "names, preferred first")
    expectEqual(SetupLabels.spacings("マイMuseDiveショートカット"),
                ["マイMuseDiveショートカット", "マイMuseDive ショートカット", "マイ MuseDiveショートカット", "マイ MuseDive ショートカット"],
                "with and without the spaces the reader puts in")
    expectEqual(SetupLabels.spacings("Talk to MuseDive"), ["Talk to MuseDive"], "Latin text stays as it is")
    expect(SetupLabels.talkShortcuts.contains("MuseDive に話しかける"), "the spaced Japanese name is accepted")
    expect(SetupLabels.talkShortcuts.contains("Muse に話しかける"), "the intent's Japanese title as the app writes it")
    expect(!SetupLabels.talkShortcuts.contains("話しかける"), "a name another app's shortcut may have")
    expect(SetupScript.keyboard.labels.isSuperset(of: ["allow", "許可", "musedive", "keyboards", "settings"]), "labels are folded and nested ones count")
    expectEqual(SetupScript.all.map(\.task), SetupTask.allCases, "one script per task")
}

await scenario("a result's trace line holds names and numbers only") {
    let failed = SetupResult(task: .keyboard, outcome: .failed(.switchUnreadable, step: 3), seconds: [1.24, 2, 0.5, 0.25])
    expectEqual(failed.traceLine(of: 5), "setup task=keyboard outcome=failed reason=switchUnreadable step=3 steps=5 done=4 secs=1.2,2.0,0.5,0.2")
    let run = SetupResult(task: .createShortcut, outcome: .failed(.run(.labelNotFound), step: nil), seconds: [])
    expectEqual(run.traceLine(of: 5), "setup task=createShortcut outcome=failed reason=labelNotFound step=- steps=5 done=0 secs=-")
    expectEqual(SetupResult(task: .liveActivities, outcome: .skipped, seconds: []).traceLine(of: 3),
                "setup task=liveActivities outcome=skipped reason=- step=- steps=3 done=0 secs=-")
}

// MARK: The shortcut

await scenario("createShortcut: a long press on the tile's icon makes the shortcut") {
    let phone = setupPhone(showing: .app(.shortcuts))
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.library, ["Talk to MuseDive"], "library")
    expectEqual(run.clicked, ["tile icon", "New Shortcut"], "held the icon, then the menu item")
    expectEqual(run.holds.map(\.command), ["press_for 1000"], "one long press")
    expectEqual(phone.sideEffects, [.shortcutCreated], "side effects")
    expect(!phone.shortcuts.editorOpen, "back from the new shortcut's editor")
}

await scenario("createShortcut: already made") {
    let phone = setupPhone(showing: .app(.shortcuts))
    phone.settings.library = ["Talk to MuseDive"]
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .alreadyDone, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, [], "nothing pressed")
    expectEqual(phone.settings.library, ["Talk to MuseDive"], "no second one")
}

await scenario("createShortcut in Japanese, the heading read with a space") {
    var texts = SimSetupTexts.japanese
    texts.myShortcuts = "マイ MuseDiveショートカット"
    let phone = setupPhone(texts, showing: .app(.shortcuts))
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.library, ["MuseDiveに話しかける"], "library")
    expectEqual(run.clicked, ["tile icon", "新規ショートカット"], "presses")

    // An old shortcut the owner named like the tile: Single-Tap could not tell it from another app's, so one is made.
    let old = setupPhone(texts, showing: .app(.shortcuts))
    old.settings.library = ["話しかける"]
    let again = await setUp(.createShortcut, on: old)
    expectEqual(again.result.outcome, .done, "a shortcut by the app's name is made")
    expectSafe(again)
    expectEqual(again.clicked, ["tile icon", "新規ショートカット"], "the tile, not the old shortcut's row of the same name")
    expectEqual(old.settings.library, ["話しかける", "MuseDiveに話しかける"], "library")
}

await scenario("createShortcut: the long press opens no menu") {
    let phone = setupPhone(showing: .app(.shortcuts))
    phone.shortcuts.menuFails = true
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .failed(.run(.labelNotFound), step: 3), "stops at New Shortcut")
    expectSafe(run)
    expectEqual(phone.settings.library, [], "library")
}

// MARK: Single-Tap

await scenario("assignSingleTap: through Accessibility to the end of the list") {
    let phone = setupPhone()
    phone.settings.library = ["Talk to MuseDive"]
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.picked, ["Single-Tap": "Talk to MuseDive"], "chosen")
    expectEqual(phone.sideEffects, [.settingChanged("Single-Tap")], "side effects")
    expectEqual(phone.settings.path.last, "AssistiveTouch", "back on AssistiveTouch")
    expectEqual(Array(run.clicked.prefix(4)), ["Accessibility", "Touch", "AssistiveTouch", "Single-Tap"], "the way")
}

await scenario("assignSingleTap: already assigned") {
    let phone = setupPhone()
    phone.settings.library = ["Talk to MuseDive"]
    phone.settings.picked = ["Single-Tap": "Talk to MuseDive"]
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .alreadyDone, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["Accessibility", "Touch", "AssistiveTouch"], "stops on the AssistiveTouch page")
    expectEqual(phone.sideEffects, [], "nothing changed")
}

await scenario("assignSingleTap in Japanese") {
    let phone = setupPhone(.japanese)
    phone.settings.library = ["MuseDiveに話しかける"]
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.picked, ["シングルタップ": "MuseDiveに話しかける"], "chosen")

    // A short list: both shortcuts show at once, and the app's own is preferred to the owner's.
    let both = setupPhone(.japanese)
    both.settings.library = ["話しかける", "MuseDiveに話しかける"]
    both.settings.pages["シングルタップ"]?.rows.removeFirst(20)
    let preferred = await setUp(.assignSingleTap, on: both)
    expectEqual(preferred.result.outcome, .done, "outcome")
    expectSafe(preferred)
    expectEqual(both.settings.picked, ["シングルタップ": "MuseDiveに話しかける"], "the app's shortcut")

    let manual = setupPhone(.japanese)
    manual.settings.library = ["Muse に話しかける"]
    manual.settings.picked = ["シングルタップ": "Muse に話しかける"]
    let again = await setUp(.assignSingleTap, on: manual)
    expectEqual(again.result.outcome, .alreadyDone, "the shortcut made by hand from the action counts")
    expectEqual(manual.sideEffects, [], "nothing changed")
}

await scenario("assignSingleTap: no shortcut in the library") {
    let phone = setupPhone()
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .failed(.run(.labelNotFound), step: 7), "stops looking down the list")
    expectSafe(run)
    expectEqual(phone.sideEffects, [], "nothing chosen")
}

// MARK: The keyboard

await scenario("keyboard: both switches, the alert, and the back button that reads MuseDive too") {
    let phone = setupPhone()
    let run = await setUp(.keyboard, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(run.links, [.appSettings], "links")
    expectEqual(run.clicked, ["Keyboards", "MuseDive switch", "Allow Full Access switch", "Allow"], "presses")
    expectEqual(phone.sideEffects, [.settingChanged("MuseDive"), .settingChanged("Allow Full Access")], "side effects")
    let page = run.presses[1].screen.lines.filter { $0.text == "musedive" }
    expectEqual(page.count, 2, "the Keyboards page shows MuseDive twice: back button and row")
    expect(run.presses[1].pointer.y / 844 > PlanExecutor.navigationBarBottom, "the row's switch was clicked")
}

await scenario("keyboard: a switch already on is not clicked") {
    let all = setupPhone()
    all.settings.switchedOn.formUnion(["MuseDive", "Allow Full Access"])
    let done = await setUp(.keyboard, on: all)
    expectEqual(done.result.outcome, .alreadyDone, "outcome")
    expectSafe(done)
    expectEqual(done.clicked, ["Keyboards"], "only the way there")

    let half = setupPhone()
    half.settings.switchedOn.insert("MuseDive")
    let run = await setUp(.keyboard, on: half)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["Keyboards", "Allow Full Access switch", "Allow"], "only the switch that was off")
}

await scenario("keyboard: the settings link lands on the first page of Settings") {
    let phone = setupPhone()
    let run = await setUp(.keyboard, on: phone, landing: ["Settings"])
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expect(run.clicked.starts(with: ["Apps", "MuseDive", "Keyboards"]), "walked there: \(run.clicked)")
    expect(phone.settings.switchedOn.isSuperset(of: ["MuseDive", "Allow Full Access"]), "both on")
}

await scenario("keyboard in Japanese") {
    let phone = setupPhone(.japanese)
    let run = await setUp(.keyboard, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["キーボード", "MuseDive switch", "フルアクセスを許可 switch", "許可"], "presses")
    expect(phone.settings.switchedOn.isSuperset(of: ["MuseDive", "フルアクセスを許可"]), "both on")
}

await scenario("keyboard: a capture that measures no colour") {
    let phone = setupPhone()
    phone.options.coloursUnknown = true
    let run = await setUp(.keyboard, on: phone)
    expectEqual(run.result.outcome, .failed(.switchUnreadable, step: 3), "stops at the first switch")
    expectSafe(run)
    expectEqual(run.clicked, ["Keyboards"], "no switch clicked")
}

// MARK: Live Activities

await scenario("liveActivities: only when they are off") {
    let on = setupPhone()
    let skipped = await setUp(.liveActivities, on: on, liveActivitiesOn: true)
    expectEqual(skipped.result.outcome, .skipped, "outcome")
    expect(on.sent.isEmpty && skipped.links.isEmpty, "nothing sent")

    let off = setupPhone()
    off.settings.switchedOn.remove("Live Activities")
    let run = await setUp(.liveActivities, on: off)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(off.sideEffects, [.settingChanged("Live Activities")], "side effects")
}

finish("SetupScript")
