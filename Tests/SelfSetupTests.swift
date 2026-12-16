import Foundation

// "Let MuseDive set up the rest" (SelfSetup.swift): which tasks one run carries out, in which order, and how.

// The app's own settings come first (their link opens only from MuseDive in front), and the shortcut comes before
// Single-Tap, which lists only shortcuts that exist.
expectEqual(Set(SelfSetup.order), Set(SetupTask.allCases))
expectEqual(SelfSetup.order.count, SetupTask.allCases.count)
let position = { (task: SetupTask) in SelfSetup.order.firstIndex(of: task)! }
expect(position(.createShortcut) < position(.assignSingleTap))
expect(position(.keyboard) < position(.createShortcut))
expect(position(.liveActivities) < position(.createShortcut))

// Settled without the screen: what the app already knows is on, and Single-Tap without a shortcut to give it.
let nothingKnown = SelfSetup.Known(liveActivitiesEnabled: false, keyboardSeen: false)
let allKnown = SelfSetup.Known(liveActivitiesEnabled: true, keyboardSeen: true)
for task in SetupTask.allCases { expectEqual(SelfSetup.settled(task, known: nothingKnown, earlier: [:]), nil, "\(task)") }
expectEqual(SelfSetup.settled(.liveActivities, known: allKnown, earlier: [:]), .alreadyDone)
expectEqual(SelfSetup.settled(.keyboard, known: allKnown, earlier: [:]), .alreadyDone)
expectEqual(SelfSetup.settled(.createShortcut, known: allKnown, earlier: [:]), nil)
expectEqual(SelfSetup.settled(.assignSingleTap, known: allKnown, earlier: [:]), nil)
for made in [SetupResult.Outcome.done, .alreadyDone] {
    expectEqual(SelfSetup.settled(.assignSingleTap, known: nothingKnown, earlier: [.createShortcut: made]), nil)
}
for missing in [SetupResult.Outcome.skipped, .failed(.run(.labelNotFound), step: 3), .failed(.outOfReach, step: nil)] {
    expectEqual(SelfSetup.settled(.assignSingleTap, known: nothingKnown, earlier: [.createShortcut: missing]), .skipped)
}

// From MuseDive in front a task starts as it is written; from anywhere else it first comes back to MuseDive, because
// the settings link and MuseDive's link to its page in Shortcuts only work from there.
let comeBack = SetupStep.plan(.open(names: [AppName.display]))
for task in [SetupTask.keyboard, .liveActivities] {
    let base = SetupScript.script(for: task)
    expectEqual(SelfSetup.script(for: task, appInFront: true), base, "\(task)")
    let fromElsewhere = SelfSetup.script(for: task, appInFront: false)
    expectEqual(fromElsewhere.task, task)
    expectEqual(fromElsewhere.need, base.need)
    expectEqual(fromElsewhere.steps, [comeBack] + base.steps, "\(task)")
}
let link = SetupStep.tapShown(SetupLabels.shortcutsLink, wait: SelfSetup.linkWait)
expectEqual(SelfSetup.script(for: .createShortcut, appInFront: true).steps, [link] + SetupScript.createShortcut.steps)
expectEqual(SelfSetup.script(for: .createShortcut, appInFront: false).steps, [comeBack, link] + SetupScript.createShortcut.steps)
// Single-Tap opens Settings by itself.
for front in [true, false] { expectEqual(SelfSetup.script(for: .assignSingleTap, appInFront: front), SetupScript.assignSingleTap) }
expectEqual(SelfSetup.comeBack, PilotPlan(steps: [.open(names: [AppName.display])]))

// The link's title as the reader may see it: MuseDive's name with or without a space before Japanese.
for title in ["MuseDive shortcuts", "MuseDiveのショートカット", "MuseDive のショートカット", "Shortcuts", "ショートカット"] {
    expect(SetupLabels.shortcutsLink.contains(title), title)
}
// The script looks for the link's title, so the run knows to read it.
expect(SelfSetup.script(for: .createShortcut, appInFront: true).labels.isSuperset(of: SetupLabels.shortcutsLink.map(ScreenText.fold)))

// A run goes on after a task that failed on its own screen, not after one that stopped the run itself.
for reason in [RunReport.Reason.cancelled, .captureLost, .inputFailed] {
    expect(!SelfSetup.goesOn(after: .failed(.run(reason), step: 2)), "\(reason)")
    expect(!SelfSetup.goesOn(after: .failed(.run(reason), step: nil)), "\(reason) before the first step")
}
for outcome in [SetupResult.Outcome.done, .alreadyDone, .skipped, .failed(.run(.labelNotFound), step: 4),
                .failed(.run(.deadline), step: 6), .failed(.switchUnreadable, step: 3), .failed(.linkNotOpened, step: 0)] {
    expect(SelfSetup.goesOn(after: outcome), "\(outcome)")
}

// Hand-made steps are offered for whatever MuseDive could not do.
expect(SelfSetup.needsHand(.skipped))
expect(SelfSetup.needsHand(.failed(.switchStayedOff, step: 4)))
expect(!SelfSetup.needsHand(.done))
expect(!SelfSetup.needsHand(.alreadyDone))

// Every task gets time for its steps, the longest walk through Settings included, but not without end.
for task in SetupTask.allCases {
    for front in [true, false] {
        let script = SelfSetup.script(for: task, appInFront: front)
        let budget = SelfSetup.budget(script)
        expect(budget >= 60 && budget <= 240, "\(task) \(budget)")
    }
}
expect(SelfSetup.budget(SelfSetup.script(for: .keyboard, appInFront: false)) > SelfSetup.budget(SetupScript.liveActivities))
finish("SelfSetup")
