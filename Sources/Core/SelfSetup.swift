import Foundation

extension SetupLabels {
    /// The title of MuseDive's link to its page in Shortcuts (SwiftUI's ShortcutsLink): iOS writes it as
    /// "<app> shortcuts" / "<app>のショートカット", or only "Shortcuts" on some systems.
    static let shortcutsLink = ["\(AppName.display) shortcuts", "\(AppName.display) Shortcuts"]
        + spacings("\(AppName.display)のショートカット") + ["Shortcuts", "ショートカット"]
}

/// "Let MuseDive set up the rest": every setup task in one run that starts on MuseDive's setup screen, so that the
/// screen sharing goes on from one task to the next, and that ends back in MuseDive.
enum SelfSetup {
    /// The app's own settings first: the settings link opens only while MuseDive is in front, which it is when the
    /// run starts. Then the shortcut, from MuseDive's link to its page in Shortcuts, and Single-Tap last: it offers
    /// only shortcuts that exist.
    static let order: [SetupTask] = [.keyboard, .liveActivities, .createShortcut, .assignSingleTap]

    /// What the app knows without looking at the screen.
    struct Known: Equatable, Sendable {
        var liveActivitiesEnabled: Bool
        /// The keyboard has reached the app, which it can only with Full Access on.
        var keyboardSeen: Bool
    }

    /// Seconds MuseDive's setup screen may take to show the link once MuseDive is back in front.
    static let linkWait = 4.0

    /// Ends the run where it began.
    static let comeBack = PilotPlan(steps: [.open(names: SetupLabels.app)])

    /// The outcome of a task that needs no screen; nil when the task has to be carried out.
    static func settled(_ task: SetupTask, known: Known, earlier: [SetupTask: SetupResult.Outcome]) -> SetupResult.Outcome? {
        switch task {
        case .liveActivities: return known.liveActivitiesEnabled ? .alreadyDone : nil
        case .keyboard: return known.keyboardSeen ? .alreadyDone : nil
        case .createShortcut: return nil
        case .assignSingleTap:
            switch earlier[.createShortcut] {
            case .done?, .alreadyDone?, nil: return nil
            case .skipped?, .failed?: return .skipped
            }
        }
    }

    /// The task's script as this run carries it out. `appInFront`: MuseDive is on screen as the task begins; when it is
    /// not, the task first comes back to it, because the links it starts from only open from MuseDive.
    static func script(for task: SetupTask, appInFront: Bool) -> SetupScript {
        let base = SetupScript.script(for: task)
        let back: [SetupStep] = appInFront ? [] : [.plan(.open(names: SetupLabels.app))]
        switch task {
        case .keyboard, .liveActivities:
            return SetupScript(task: task, need: base.need, steps: back + base.steps)
        case .createShortcut:
            return SetupScript(task: task, need: base.need,
                               steps: back + [.tapShown(SetupLabels.shortcutsLink, wait: linkWait)] + base.steps)
        case .assignSingleTap:
            return base
        }
    }

    /// Whether the run goes on to the next task. Not when it was stopped, the board stopped answering or the screen
    /// sharing ended: the next task would fail the same way.
    static func goesOn(after outcome: SetupResult.Outcome) -> Bool {
        guard case .failed(.run(let reason), _) = outcome else { return true }
        return ![.cancelled, .captureLost, .inputFailed].contains(reason)
    }

    /// Whether the owner is shown how to do the task by hand.
    static func needsHand(_ outcome: SetupResult.Outcome) -> Bool {
        switch outcome {
        case .done, .alreadyDone: false
        case .skipped, .failed: true
        }
    }

    /// Seconds a task may take: 30 to get going plus 10 per step (a scroll through a list of apps takes several
    /// strokes), within 60...240.
    static func budget(_ script: SetupScript) -> Double {
        min(240, max(60, 30 + 10 * Double(script.steps.map(count).reduce(0, +))))
    }

    private static func count(_ step: SetupStep) -> Int {
        if case .ensure(_, _, let otherwise) = step { return 1 + otherwise.map(count).reduce(0, +) }
        return 1
    }
}
