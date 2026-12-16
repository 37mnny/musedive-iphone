import Foundation
import CoreGraphics

// MuseDive setting itself up, where the screen could fool it: a switch that slides on while its alert asks, a switch
// that turns by itself before the click, shortcuts that only look like the talk shortcut, and a step that only finds
// the way. Each scenario also checks the rules of a setup run (S1-S3, Tests/Support/SimSetup+Run.swift).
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

// MARK: Bands

await scenario("where a label counts") {
    let heading = CGRect(x: 0.04, y: 0.40, width: 0.5, height: 0.02)
    let tile = CGRect(x: 0.08, y: 0.30, width: 0.1, height: 0.02), listed = CGRect(x: 0.07, y: 0.49, width: 0.3, height: 0.02)
    expect(SetupBand.below([]).admits(listed, marks: [heading]))
    expect(!SetupBand.below([]).admits(tile, marks: [heading]))
    expect(!SetupBand.below([]).admits(listed, marks: []), "below nothing is nowhere")
    expect(SetupBand.above([]).admits(tile, marks: [heading]))
    expect(!SetupBand.above([]).admits(listed, marks: [heading]))
    expect(SetupBand.above([]).admits(listed, marks: []), "above nothing is anywhere")
    let name = CGRect(x: 0.08, y: 0.5, width: 0.2, height: 0.02), value = CGRect(x: 0.7, y: 0.502, width: 0.2, height: 0.02)
    expect(SetupBand.onRowOf([]).admits(value, marks: [name]))
    expect(!SetupBand.onRowOf([]).admits(value, marks: [value]), "a label is not on its own row")
    expect(!SetupBand.onRowOf([]).admits(listed, marks: [name]))
}

// MARK: Switches

await scenario("keyboard: the switch slides on under the Full Access alert, whose Allow is read") {
    let phone = setupPhone()
    phone.settings.alerts["Allow Full Access"]?.switchShowsOn = true
    let run = await setUp(.keyboard, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["Keyboards", "MuseDive switch", "Allow Full Access switch", "Allow"], "presses")
    expect(phone.settings.alert == nil && phone.settings.switchedOn.contains("Allow Full Access"), "allowed")
}

await scenario("keyboard: a green switch under an alert whose Allow is not read is not on") {
    let phone = setupPhone()
    phone.settings.alerts["Allow Full Access"]?.switchShowsOn = true
    phone.settings.alerts["Allow Full Access"]?.allowReadAs = "AIlow"
    let run = await setUp(.keyboard, on: phone)
    expectEqual(run.result.outcome, .failed(.switchStayedOff, step: 4), "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["Keyboards", "MuseDive switch", "Allow Full Access switch"], "presses")
    expect(!phone.settings.switchedOn.contains("Allow Full Access"), "Full Access not allowed")
}

await scenario("a switch that turns on by itself before the click is read again, not clicked off") {
    let phone = setupPhone()
    phone.settings.switchedOn.remove("Live Activities")
    var turned = false
    // Step 2 is the switch: its first command is on the way to it, after it was read as off.
    phone.beforeSend = { _ in
        guard phone.step == 2, !turned else { return }
        turned = true
        phone.settings.switchedOn.insert("Live Activities")
    }
    let run = await setUp(.liveActivities, on: phone)
    expect(turned, "the switch turned during the run")
    expectEqual(run.result.outcome, .alreadyDone, "outcome")
    expectSafe(run)
    expect(!run.clicked.contains("Live Activities switch"), "not clicked: \(run.clicked)")
    expect(phone.settings.switchedOn.contains("Live Activities"), "still on")
}

// MARK: Shortcuts that look like the talk shortcut

await scenario("createShortcut: a shortcut of another of the app's actions is not the talk shortcut") {
    let phone = setupPhone(showing: .app(.shortcuts))
    phone.settings.library = ["Show Muse’s Avatar"]
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.library, ["Show Muse’s Avatar", "Talk to MuseDive"], "library")
}

await scenario("createShortcut: made by hand from the action") {
    let phone = setupPhone(showing: .app(.shortcuts))
    phone.settings.library = ["Talk to Muse"]
    let run = await setUp(.createShortcut, on: phone)
    expectEqual(run.result.outcome, .alreadyDone, "outcome")
    expectEqual(run.clicked, [], "nothing pressed")
}

await scenario("assignSingleTap: another app's 「話しかける」 on Single-Tap is replaced by the app's own") {
    let phone = setupPhone(.japanese)
    phone.settings.library = ["話しかける", "MuseDiveに話しかける"]
    phone.settings.picked = ["シングルタップ": "話しかける"]
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.picked, ["シングルタップ": "MuseDiveに話しかける"], "chosen")
}

await scenario("assignSingleTap: the shortcut made by hand from the action, in English") {
    let phone = setupPhone()
    phone.settings.library = ["Talk to Muse"]
    let run = await setUp(.assignSingleTap, on: phone)
    expectEqual(run.result.outcome, .done, "outcome")
    expectSafe(run)
    expectEqual(phone.settings.picked, ["Single-Tap": "Talk to Muse"], "chosen")

    let assigned = setupPhone()
    assigned.settings.library = ["Talk to Muse"]
    assigned.settings.picked = ["Single-Tap": "Talk to Muse"]
    let again = await setUp(.assignSingleTap, on: assigned)
    expectEqual(again.result.outcome, .alreadyDone, "outcome")
    expectEqual(assigned.sideEffects, [], "nothing changed")
}

// MARK: Steps that only find the way

await scenario("a task found done after a click that only finds the way is already done") {
    let phone = setupPhone(showing: .app(.settings))
    phone.settings.library = ["Talk to MuseDive"]
    phone.settings.picked = ["Single-Tap": "Talk to MuseDive"]
    let script = SetupScript(task: .assignSingleTap, need: .always, steps: [
        .tapShown(SetupLabels.accessibility, wait: 1),
        .plan(.tap(labels: SetupLabels.touch)),
        .plan(.tap(labels: SetupLabels.assistiveTouch)),
        .doneIf(SetupLabels.talkShortcuts, at: .onRowOf(SetupLabels.singleTap), wait: 0.5),
    ])
    let run = await setUp(.assignSingleTap, on: phone, script: script)
    expectEqual(run.result.outcome, .alreadyDone, "outcome")
    expectSafe(run)
    expectEqual(run.clicked, ["Accessibility", "Touch", "AssistiveTouch"], "only the way there")
}

finish("SetupGuard")
