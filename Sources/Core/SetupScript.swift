import Foundation
import CoreGraphics

/// What MuseDive sets up on the phone by itself once the board works and AssistiveTouch is on.
enum SetupTask: String, CaseIterable, Sendable { case createShortcut, assignSingleTap, keyboard, liveActivities }

/// A page the app opens for a setup step: Core does not reach UIKit.
enum SetupLink: Equatable, Sendable { case url(String), appSettings }

/// One step of a setup script. Only the app runs these; they are not part of the plan language Muse writes.
/// Labels are tried in the order given (the first one shown wins) and only below the navigation bar, where a page
/// repeats its own title or the previous page's ("MuseDive" is both the back button and a switch row).
indirect enum SetupStep: Equatable, Sendable {
    /// An ordinary plan step, carried out and checked as in a plan.
    case plan(PilotPlan.Step)
    /// The task is already done when a label shows within `wait` seconds (in `at`, when given). It then ends as
    /// already done whatever the steps before did: those only find the way.
    case doneIf([String], at: SetupBand? = nil, wait: Double)
    /// A label has to show within `wait` seconds, or the task fails here.
    case expect([String], at: SetupBand? = nil, wait: Double)
    /// When no label shows within `wait`, `otherwise` is carried out and a label has to show after it.
    case ensure([String], wait: Double, otherwise: [SetupStep])
    /// Clicks a label that shows within `wait`; fails when none does.
    case tapShown([String], wait: Double)
    /// Clicks a label only if one shows within `wait`.
    case tapIfPresent([String], wait: Double)
    /// Presses for `ms` at `offsetPoints` from the centre of the label (in `at`, when given): the icon over a tile's title.
    case hold([String], at: SetupBand? = nil, offsetPoints: CGVector, ms: Int)
    /// The switch on the label's row ends up on: clicked only when it is off. When one of `accept` shows after the
    /// click (the button of an alert that asks first), that is clicked too.
    case switchOn([String], accept: [String] = [])
    /// Scrolls down until a label shows.
    case scrollToFind([String], maxScrolls: Int)
    case openURL(String)
    case openAppSettings
}

/// Where on the page a label counts, by other labels on it.
enum SetupBand: Equatable, Sendable {
    /// On the row of one of these (a setting's value beside its name); nowhere while none shows.
    case onRowOf([String])
    /// Under one of these (a list under its heading); nowhere while none shows.
    case below([String])
    /// Over every one of these that shows; anywhere while none shows.
    case above([String])

    var labels: [String] {
        switch self { case .onRowOf(let labels), .below(let labels), .above(let labels): labels }
    }

    /// Whether a label at `rect` counts, given where the band's own labels (`marks`) are.
    func admits(_ rect: CGRect, marks: [CGRect]) -> Bool {
        switch self {
        case .onRowOf: marks.contains { $0 != rect && abs($0.midY - rect.midY) < max($0.height, rect.height) / 2 }
        case .below: marks.contains { rect.midY > $0.maxY }
        case .above: marks.allSatisfy { rect.midY < $0.minY }
        }
    }
}

struct SetupScript: Equatable, Sendable {
    enum Need: Sendable { case always, liveActivitiesOff }
    let task: SetupTask
    let need: Need
    let steps: [SetupStep]

    /// Every label the script may look for, folded.
    var labels: Set<String> { Set(steps.flatMap(Self.labels).map(ScreenText.fold)) }

    private static func labels(of step: SetupStep) -> [String] {
        switch step {
        case .plan(.open(let names)): names
        case .plan(.tap(let labels)), .plan(.see(let labels)): labels
        case .plan: []
        case .doneIf(let labels, let band, _), .expect(let labels, let band, _), .hold(let labels, let band, _, _):
            labels + (band?.labels ?? [])
        case .ensure(let labels, _, let otherwise): labels + otherwise.flatMap(Self.labels)
        case .tapShown(let labels, _), .tapIfPresent(let labels, _), .scrollToFind(let labels, _): labels
        case .switchOn(let labels, let accept): labels + accept
        case .openURL, .openAppSettings: []
        }
    }
}

/// What the app knows that decides whether a task is needed at all.
struct SetupContext: Sendable {
    var liveActivitiesEnabled: Bool
}

enum SetupReason: Equatable, Sendable {
    case run(RunReport.Reason)
    /// The switch's colour was neither the on-green nor a plain grey.
    case switchUnreadable
    case switchStayedOff
    case linkNotOpened
    /// The spot to press beside a label is outside where a click may land.
    case outOfReach

    var code: String {
        switch self {
        case .run(let reason): reason.rawValue
        case .switchUnreadable: "switchUnreadable"
        case .switchStayedOff: "switchStayedOff"
        case .linkNotOpened: "linkNotOpened"
        case .outOfReach: "outOfReach"
        }
    }
}

struct SetupResult: Equatable, Sendable {
    enum Outcome: Equatable, Sendable {
        case done, alreadyDone, skipped
        /// `step` is nil when the run stopped before its first step.
        case failed(SetupReason, step: Int?)
    }
    let task: SetupTask
    let outcome: Outcome
    /// Seconds each step took, in order.
    let seconds: [Double]

    /// One line for the debug trace: names and numbers only.
    func traceLine(of total: Int) -> String {
        let (name, reason, step): (String, String, String)
        switch outcome {
        case .done: (name, reason, step) = ("done", "-", "-")
        case .alreadyDone: (name, reason, step) = ("alreadyDone", "-", "-")
        case .skipped: (name, reason, step) = ("skipped", "-", "-")
        case .failed(let why, let at): (name, reason, step) = ("failed", why.code, at.map(String.init) ?? "-")
        }
        let secs = seconds.isEmpty ? "-" : seconds.map { String(format: "%.1f", $0) }.joined(separator: ",")
        return "setup task=\(task.rawValue) outcome=\(name) reason=\(reason) step=\(step) steps=\(total) done=\(seconds.count) secs=\(secs)"
    }
}

/// An iOS switch read from its average colour: the on-track is green, the off-track and the knob are grey or white
/// (black around it in dark mode).
enum SwitchState: Equatable, Sendable {
    case on, off, unknown

    init(_ colour: ScreenColour?) {
        guard let colour else { self = .unknown; return }
        let lead = colour.green - max(colour.red, colour.blue)
        // 0.12: the green track (0.20, 0.78, 0.35) with the white knob and some of the row around it still leads by
        // about 0.2; a grey switch leads by under 0.02. Between the two the reading is not trusted either way.
        if lead >= 0.12 { self = .on } else if lead <= 0.04, abs(colour.red - colour.blue) <= 0.08 { self = .off } else { self = .unknown }
    }
}
