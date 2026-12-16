#if !LAB_PAD
import ActivityKit
import UIKit

/// Live progress of "Let MuseDive set up the rest", for the setup screen.
@MainActor
final class SelfSetupState: ObservableObject {
    enum TaskState: Equatable {
        case waiting
        /// `step` counts from 1.
        case running(step: Int, of: Int)
        case finished(SetupResult.Outcome)
        /// The run ended before it came to the task.
        case notRun
    }

    @Published private(set) var running = false
    @Published private(set) var states = [SetupTask: TaskState]()
    private var turn: UUID?

    var hasRun: Bool { !states.isEmpty }
    func state(of task: SetupTask) -> TaskState { states[task] ?? .waiting }

    /// Tasks the owner still has to do by hand after the last run.
    var leftToHand: [SetupTask] {
        SelfSetup.order.filter { task in
            switch state(of: task) {
            case .finished(let outcome): SelfSetup.needsHand(outcome)
            case .notRun: true
            case .waiting, .running: false
            }
        }
    }

    fileprivate func begin() -> UUID {
        let id = UUID()
        turn = id
        running = true
        states = Dictionary(uniqueKeysWithValues: SelfSetup.order.map { ($0, TaskState.waiting) })
        return id
    }

    fileprivate func set(_ task: SetupTask, _ state: TaskState) { states[task] = state }

    /// A stopped run may end after the next one has begun; only the run whose turn it is ends the progress.
    fileprivate func end(_ id: UUID) {
        guard turn == id else { return }
        running = false
        for task in SelfSetup.order {
            if case .waiting = state(of: task) { states[task] = .notRun }
            if case .running = state(of: task) { states[task] = .notRun }
        }
    }
}

extension PilotSession {
    /// From one press on the setup screen: brings up the board, the sharing and the pointer as a plan would, then
    /// carries out every setup task in one run (so the sharing is never stopped between them) and comes back to
    /// MuseDive. Tasks already done are skipped; each task's result is kept for the setup screen and IntentTrace.
    func setUpByItself() {
        guard !busy else { return }
        let id = selfSetup.begin()
        IntentTrace.note("setup run requested")
        start(always: { session in session.selfSetup.end(id) }) { session in
            await session.runSelfSetup()
            guard !Task.isCancelled else { return }
            await session.settleAfterWork()
        }
    }

    private func runSelfSetup() async {
        let defaults = UserDefaults.standard
        let known = SelfSetup.Known(liveActivitiesEnabled: ActivityAuthorizationInfo().areActivitiesEnabled,
                                    keyboardSeen: defaults.bool(forKey: SetupProgress.Key.keyboardSeen))
        let total = SelfSetup.order.count
        let outcomes: [SetupTask: SetupResult.Outcome]? = await withRunner { runner in
            var outcomes = [SetupTask: SetupResult.Outcome]()
            for (index, task) in SelfSetup.order.enumerated() {
                guard !Task.isCancelled else { break }
                show(running: String(localized: "Setting up \(index + 1) of \(total)"))
                if let settled = SelfSetup.settled(task, known: known, earlier: outcomes) {
                    outcomes[task] = settled
                    selfSetup.set(task, .finished(settled))
                    IntentTrace.note(SetupResult(task: task, outcome: settled, seconds: []).traceLine(of: 0) + " settled")
                    continue
                }
                let result = await carryOut(task, with: runner, known: known)
                outcomes[task] = result.outcome
                selfSetup.set(task, .finished(result.outcome))
                remember(result)
                guard SelfSetup.goesOn(after: result.outcome) else { break }
            }
            if !Task.isCancelled, UIApplication.shared.applicationState != .active {
                runner.onStep = nil
                show(running: String(localized: "Coming back to \(AppName.display)"))
                let report = await runner.run(SelfSetup.comeBack, deadline: clock.now + 60)
                IntentTrace.note("setup comeBack " + report.traceLine(of: SelfSetup.comeBack.steps.count))
            }
            return outcomes
        }
        if Task.isCancelled && stopNoted { return }
        guard let outcomes else {
            tell(String(localized: "\(AppName.display) could not start setting up: the board, the screen sharing or the pointer is not ready."), problem: true)
            return
        }
        let left = SelfSetup.order.filter { outcomes[$0].map(SelfSetup.needsHand) ?? true }
        tell(left.isEmpty ? String(localized: "The round button, the keyboard and Live Activities are set up.")
                          : String(localized: "\(AppName.display) could not set up everything. The setup screen shows what is left to do by hand."),
             problem: !left.isEmpty)
    }

    private func carryOut(_ task: SetupTask, with runner: PlanExecutor, known: SelfSetup.Known) async -> SetupResult {
        let script = SelfSetup.script(for: task, appInFront: UIApplication.shared.applicationState == .active)
        let count = script.steps.count
        selfSetup.set(task, .running(step: 1, of: count))
        runner.onStep = { [weak self] index in self?.selfSetup.set(task, .running(step: index + 1, of: count)) }
        let mark = trace.count
        let result = await runner.runSetup(script, context: SetupContext(liveActivitiesEnabled: known.liveActivitiesEnabled),
                                           deadline: clock.now + SelfSetup.budget(script), open: openLink)
        IntentTrace.note(result.traceLine(of: count))
        // The runner's notes hold stage names, counts and positions, never text read from the screen.
        if case .failed = result.outcome { for line in trace.dropFirst(mark).suffix(12) { IntentTrace.note("setup| " + line) } }
        return result
    }

    /// Opens the app's settings or a link. iOS opens them only for the app in front, which the script made sure of;
    /// the app may still be finishing coming to the front.
    private func openLink(_ link: SetupLink) async -> Bool {
        for _ in 0..<20 where UIApplication.shared.applicationState != .active { await clock.sleep(0.1) }
        guard UIApplication.shared.applicationState == .active else { return false }
        let url = switch link {
        case .appSettings: URL(string: UIApplication.openSettingsURLString)
        case .url(let text): URL(string: text)
        }
        guard let url else { return false }
        return await UIApplication.shared.open(url)
    }

    /// What MuseDive saw itself set up counts on the checklist before the round button or the keyboard is first used.
    private func remember(_ result: SetupResult) {
        guard result.outcome == .done || result.outcome == .alreadyDone else { return }
        switch result.task {
        case .assignSingleTap: UserDefaults.standard.set(true, forKey: SetupProgress.Key.roundButtonAssigned)
        case .keyboard: UserDefaults.standard.set(true, forKey: SetupProgress.Key.keyboardEnabled)
        case .createShortcut, .liveActivities: break
        }
    }
}
#endif
