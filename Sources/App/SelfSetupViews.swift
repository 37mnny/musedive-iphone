#if !LAB_PAD
import SwiftUI
import AppIntents

/// "Let MuseDive set up the rest" on the checklist: what it does, the button, and the last run's results with the
/// steps left to do by hand.
struct SelfSetupModule: View {
    let progress: SetupProgress
    @ObservedObject var selfSetup: SelfSetupState
    var busy = false
    var problem: String?
    let start: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: "auto").font(Theme.mono).foregroundStyle(Theme.ink2)
                Spacer()
                LED(color: Theme.listen, lit: progress.canSetUpRest).accessibilityHidden(true)
            }
            Text("Let \(AppName.display) set up the rest").font(.headline)
            Text("With the board connected and AssistiveTouch on, \(AppName.display) makes the round button and turns on its keyboard and Live Activities by itself: it opens Shortcuts and Settings and taps for you. Keep the iPhone unlocked and upright, and do not touch the screen until it is back here.")
                .font(.footnote).foregroundStyle(Theme.ink2)
            if !progress.canSetUpRest {
                Text("First connect the board and turn on AssistiveTouch (01 and 02).").font(.footnote)
            } else if busy {
                Text("\(AppName.display) is busy. Press “Stop” on the first screen first.").font(.footnote)
            }
            Button(action: start) {
                Text("Let \(AppName.display) set up the rest").font(Theme.Typography.button)
                    .frame(maxWidth: .infinity, minHeight: Theme.Size.primary - 16)
            }
            .buttonStyle(InstrumentKey(fill: Theme.hero))
            .disabled(!progress.canSetUpRest || busy)
            .accessibilityIdentifier("setup-rest")
            if selfSetup.hasRun {
                Divider()
                if let problem { Text(verbatim: problem).font(.footnote) }
                SelfSetupTaskList(selfSetup: selfSetup)
                let left = selfSetup.leftToHand
                if !left.isEmpty {
                    Text("Left to do by hand").font(.subheadline.bold())
                    ForEach(left, id: \.self) { task in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(ManualSteps.name(of: task)).font(.footnote.bold())
                            ManualSteps(task: task).font(.footnote).foregroundStyle(Theme.ink2)
                        }
                    }
                    if left.contains(.createShortcut) { ShortcutsLink().frame(maxWidth: .infinity, alignment: .trailing) }
                }
            }
        }
        .module()
    }
}

/// The run's progress, alone on the setup screen while MuseDive works. Nothing on it moves by itself (a spinner
/// would keep the screen from ever coming to rest), and its link to Shortcuts is the one the run clicks.
struct SelfSetupRunPanel: View {
    @ObservedObject var selfSetup: SelfSetupState
    let status: String
    let stop: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("\(AppName.display) is setting up the iPhone").font(.headline)
                    Text("Please do not touch the screen. If a sheet asks to share the screen, choose “\(SystemPath.shareEntireScreen())”.")
                        .font(.footnote)
                    if !status.isEmpty { Text(verbatim: status).font(.footnote).foregroundStyle(Theme.ink2) }
                }
                .module()
                // High on the page, so that it is on screen at the largest text sizes too.
                ShortcutsLink().frame(maxWidth: .infinity, alignment: .leading)
                SelfSetupTaskList(selfSetup: selfSetup).module()
                Button(action: stop) {
                    Text("Stop").font(Theme.Typography.button).frame(maxWidth: .infinity, minHeight: Theme.Size.primary - 16)
                }
                .buttonStyle(InstrumentKey(fill: Theme.stop))
                .accessibilityIdentifier("setup-stop")
            }
            .padding(16)
        }
        .foregroundStyle(Theme.ink)
    }
}

struct SelfSetupTaskList: View {
    @ObservedObject var selfSetup: SelfSetupState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(SelfSetup.order, id: \.self) { task in
                let state = selfSetup.state(of: task)
                HStack(alignment: .firstTextBaseline) {
                    LED(color: Theme.listen, lit: Self.succeeded(state)).accessibilityHidden(true)
                    Text(ManualSteps.name(of: task)).font(.footnote)
                    Spacer(minLength: 8)
                    Self.text(for: state).font(Theme.mono).foregroundStyle(Theme.ink2).multilineTextAlignment(.trailing)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private static func succeeded(_ state: SelfSetupState.TaskState) -> Bool {
        if case .finished(let outcome) = state { return !SelfSetup.needsHand(outcome) }
        return false
    }

    private static func text(for state: SelfSetupState.TaskState) -> Text {
        switch state {
        case .waiting: Text("Waiting")
        case .running(let step, let total): Text("Step \(step) of \(total)")
        case .notRun: Text("Not reached")
        case .finished(.done): Text("Set ✓")
        case .finished(.alreadyDone): Text("Already set ✓")
        case .finished(.skipped): Text("Skipped")
        case .finished(.failed(_, let step?)): Text("Could not (step \(step + 1))")
        case .finished(.failed(_, nil)): Text("Could not start")
        }
    }
}
#endif
