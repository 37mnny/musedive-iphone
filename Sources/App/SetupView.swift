#if !LAB_PAD
import SwiftUI
import AppIntents

struct SetupActions {
    var openMuseLink, requestPermissions, openAppSettings: () -> Void
    var findBoard: () -> Void = {}
    var openClickTest: () -> Void = {}
    var setUpRest: () -> Void = {}
    var stop: () -> Void = {}
}

/// The setup checklist, in the order it is done in. While MuseDive sets the phone up by itself, only the run's
/// progress shows: the pilot clicks MuseDive's link to Shortcuts on it, which must be the only one on screen.
struct SetupView: View {
    @Environment(\.dynamicTypeSize) private var type
    let progress: SetupProgress
    var boardName = ""
    @ObservedObject var selfSetup: SelfSetupState
    /// What the session is doing, for the run's progress (the bring-up's hints included).
    var status = ""
    /// The session is at something else (waiting for Muse, a plan), which has to be stopped first.
    var busy = false
    /// Why the last run stopped, when it did.
    var problem: String?
    let actions: SetupActions

    static var pasteHelp: String {
        let path = SystemPath.japanese ? "設定 › アプリ › そのアプリ › ほかの App からペースト" : "Settings › Apps › the app › Paste from Other Apps"
        return String(localized: "For each app text is pasted into (Notes, LINE and so on), set \(path) to “Allow”.")
    }

    var body: some View {
        GeometryReader { bounds in
            Group {
                if selfSetup.running {
                    SelfSetupRunPanel(selfSetup: selfSetup, status: status, stop: actions.stop)
                } else {
                    checklist
                }
            }
            .clipped()
            .overlay(alignment: .bottom) { Color.clear.frame(height: 0).scrollBoundary(Theme.paper) }
            .padding(.bottom, bounds.reservedBottom)
        }
        .background(Theme.paper)
        .navigationTitle(Text("Setup"))
    }

    private var checklist: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                intro
                SelfSetupModule(progress: progress, selfSetup: selfSetup, busy: busy, problem: problem, start: actions.setUpRest)
                row(.board, "Connect the board", Text("An ESP32 board (Cardputer, Stack-chan, …) running the MuseDive firmware is Muse's hands: it moves the pointer and types. Turn it on and choose it in \(SystemPath.text(.bluetooth)). It gets a ✓ once it has connected.")) {
                    if !boardName.isEmpty { Text(verbatim: boardName).font(.footnote) }
                    Button("Look for the board", action: actions.findBoard)
                }
                row(.assistiveTouch, "Turn on AssistiveTouch", Text("On iPhone the board's pointer only moves while AssistiveTouch is on. Turn on \(SystemPath.text(.assistiveTouch)) and leave “\(SystemPath.name(.dwell))” on the same page off. It gets a ✓ when the click test passes or the pointer moves for Muse.")) {
                    Button("Click test", action: actions.openClickTest)
                }
                row(.muse, "Connect Muse", Text("Muse hears what you say and decides what to do on the iPhone.")) {
                    Button(progress.musePaired ? LocalizedStringKey("Check") : LocalizedStringKey("Connect"), action: actions.openMuseLink)
                }
                row(.permissions, "Microphone, notifications and Live Activities", Text("Your voice goes to Muse, and one notice tells you when an operation ends. Nothing you say is kept on this iPhone. To talk with the round button, turn on \(SystemPath.text(.appLiveActivities)).")) {
                    if progress.microphone == .unknown || progress.notifications == .unknown {
                        Button("Allow", action: actions.requestPermissions)
                    }
                    if progress.microphone == .denied || progress.notifications == .denied || !progress.liveActivities {
                        Button("Open Settings", action: actions.openAppSettings)
                    }
                }
                row(.roundButton, "Make the round button", Text("With MuseDive's shortcut on AssistiveTouch's \(SystemPath.name(.singleTap)), one press starts talking from any app. It gets a ✓ once MuseDive has set it or it has been used.")) {
                    VStack(alignment: .leading, spacing: 8) {
                        ManualSteps(task: .createShortcut)
                        ManualSteps(task: .assignSingleTap)
                        Text("It also fits in Control Center: add “Run Shortcut” and choose the same shortcut.")
                    }
                    .font(.footnote).foregroundStyle(Theme.ink2).frame(maxWidth: .infinity, alignment: .leading)
                    ShortcutsLink()
                }
                row(.keyboard, "Type Japanese without switching apps (recommended)", Text("Muse then types Japanese without going back and forth between apps. In \(SystemPath.text(.appKeyboards)), turn on \(AppName.display) and “Allow Full Access”. \(Self.pasteHelp) It gets a ✓ once used.")) {
                    Button("Open Settings", action: actions.openAppSettings)
                }
                Text("When everything is ready, press “Prepare and wait” on the first screen. If something does not work, see Details › Troubleshooting.")
            }
            .padding(16)
        }
        .foregroundStyle(Theme.ink)
    }

    private var intro: some View {
        let layout = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
        return layout {
            FaceView(face: HomeStage.face(for: progress.allDone ? .ready : .idle), size: Theme.Size.setupFace, still: true)
                .clipShape(RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 8) {
                Text(verbatim: "setup \(progress.doneCount)/\(progress.total)").font(Theme.mono)
                HStack(spacing: 8) {
                    ForEach(SetupProgress.Item.allCases, id: \.self) { item in
                        LED(color: Theme.listen, lit: progress.done(item))
                    }
                }.accessibilityHidden(true)
                Text("\(AppName.full) lets Muse see this iPhone and operate it. Each step gets a ✓ when it is done.")
                    .font(.subheadline)
            }
        }
    }

    private func row<Control: View>(_ item: SetupProgress.Item, _ title: LocalizedStringKey, _ detail: Text,
                                    @ViewBuilder control: () -> Control) -> some View {
        let index = SetupProgress.Item.allCases.firstIndex(of: item)!
        let done = progress.done(item)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(verbatim: "0\(index + 1)").font(Theme.mono).padding(.horizontal, 5).padding(.vertical, 2)
                    .foregroundStyle(Theme.paper).background(Theme.ink, in: RoundedRectangle(cornerRadius: 4))
                Text(verbatim: item.tag).font(Theme.mono).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(Theme.ink2)
                Spacer()
                if done { Text(verbatim: "✓").font(Theme.mono).accessibilityHidden(true) }
                LED(color: Theme.listen, lit: done).accessibilityElement().accessibilityLabel(done ? Text("Set") : Text("Not set"))
            }
            Text(title).font(.headline)
            detail.font(.footnote).foregroundStyle(Theme.ink2)
            VStack(alignment: .trailing) { control() }.frame(maxWidth: .infinity, alignment: .trailing)
                .buttonStyle(InstrumentKey()).font(.subheadline.bold())
        }.module()
    }
}
#endif
