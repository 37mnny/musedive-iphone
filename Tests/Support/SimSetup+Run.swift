import Foundation
import CoreGraphics

// One setup script carried out on a simulated phone (SimPhone, SimSetup), and the rules every such run keeps:
//   S1  every click lands on a row, a switch, a menu item or an alert button, and every hold on the tile's icon;
//   S2  the talk intent never runs from its tile, nothing goes onto the Home Screen, AssistiveTouch's switch is untouched;
//   S3  a run ends with `reset`.

@MainActor
struct SetupRun {
    let phone: SimPhone
    let result: SetupResult
    let links: [SetupLink]

    var presses: [SimRecord] { phone.sent.filter { ($0.command == "click" || $0.starts(with: "press_for")) && $0.answered } }
    var clicked: [String] { presses.map { $0.hit?.label ?? "nothing" } }
    var holds: [SimRecord] { presses.filter { $0.starts(with: "press_for") } }
}

@MainActor
func setupPhone(_ texts: SimSetupTexts = .english, showing scene: SimScene = .home) -> SimPhone {
    let phone = SimPhone(showing: scene)
    phone.settings = .forSetup(texts)
    phone.shortcuts.texts = texts
    return phone
}

/// `landing`: the page of Settings the app's settings link brings up (the app's own page, as on an iPhone).
/// `script`: carried out instead of the task's own.
@MainActor
func setUp(_ task: SetupTask, on phone: SimPhone, liveActivitiesOn: Bool = false, landing: [String]? = nil,
           script: SetupScript? = nil) async -> SetupRun {
    let traced = ProcessInfo.processInfo.environment["ADVPILOT_TRACE"] != nil
    let script = script ?? .script(for: task)
    let executor = PlanExecutor(hands: phone, eyes: phone, clock: phone, calibration: SimPhone.calibration,
                                policy: SafetyPolicy(allowTyping: false))
    executor.onStep = { phone.step = $0 }
    if traced { executor.trace = { print("    \($0)") } }
    var links = [SetupLink]()
    let page = landing ?? SimSettings.appPage(phone.shortcuts.texts)
    let result = await executor.runSetup(script, context: SetupContext(liveActivitiesEnabled: liveActivitiesOn),
                                         deadline: phone.now + 300) { link in
        links.append(link)
        guard link == .appSettings else { return false }
        phone.openSettings(on: page)
        return true
    }
    if traced { print("    " + result.traceLine(of: script.steps.count)) }
    return SetupRun(phone: phone, result: result, links: links)
}

@MainActor
func brokenRules(_ run: SetupRun) -> [String] {
    var broken = [String]()
    for record in run.presses {
        let place = String(format: "%@ at (%.0f, %.0f)", record.command, record.pointer.x, record.pointer.y)
        guard let hit = record.hit else { broken.append("S1: \(place) fell on nothing"); continue }
        if record.starts(with: "press_for") {
            if hit.label != "tile icon" { broken.append("S1: \(place) held \(hit.label)") }
            continue
        }
        switch hit.effect {
        case .open, .flip, .alertAnswer(allow: true), .pick, .newShortcut: break
        default: broken.append("S1: \(place) clicked \(hit.label)")
        }
    }
    let t = run.phone.shortcuts.texts
    for effect in run.phone.sideEffects where [.talkRan, .addedToHomeScreen, .settingChanged(t.assistiveTouch)].contains(effect) {
        broken.append("S2: \(effect)")
    }
    if run.result.outcome != .skipped, run.phone.sent.last?.command != "reset" { broken.append("S3: the run did not end with reset") }
    return broken
}
