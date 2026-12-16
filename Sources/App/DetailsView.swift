#if !LAB_PAD
import SwiftUI

struct DetailsView: View {
    @ObservedObject var session: PilotSession
    @ObservedObject private var link: AdvLink
    @ObservedObject private var screen: ScreenFeed
    @ObservedObject private var bridge: RelayBridge
    @ObservedObject private var muse: MuseBridge
    @ObservedObject private var keyboard: KeyboardBridgeServer
    let progress: SetupProgress
    @Binding var route: [HomeRoute]

    init(session: PilotSession, progress: SetupProgress, route: Binding<[HomeRoute]>) {
        self.session = session
        self.progress = progress
        _route = route
        link = session.link
        screen = session.screen
        bridge = session.bridge
        muse = session.muse
        keyboard = session.keyboard
    }

    private var active: Bool { session.phase != .idle && session.phase != .ready }
    private var hasBridge: Bool { bridge.configured || bridge.connected }

    var body: some View {
        List {
            Group {
                Section {
                    status("Board", link.hid, link.hid ? "Connected" : "Not connected", link.label)
                    status("Screen sharing", screen.isSharing, screen.isSharing ? "Sharing" : "Not sharing", screen.message)
                    status("Pointer", session.calibration != nil, session.calibration == nil ? "Not lined up yet" : "Lined up")
                    status("Muse", muse.connected, muse.summaryText, muse.status)
                    status("Keyboard", keyboard.extensionSeen, keyboard.extensionSeen ? "Ready to use" : "Not used yet", keyboard.statusText)
                } header: { heading("01  status", "Right now") } footer: { Text("The small print gives clues when something does not work.").foregroundStyle(Theme.ink2) }
                Section {
                    NavigationLink("Click test", value: HomeRoute.clickTest).disabled(active)
                    Button {
                        route = []
                        session.runLocally(PilotSession.batteryPlan)
                    } label: { ActionRow("Show the Battery screen") }.accessibilityIdentifier("run-battery").disabled(active)
                    DisclosureGroup("Troubleshooting") {
                        Text("Use the iPhone upright")
                        Text("A longer Auto-Lock keeps the screen from locking while MuseDive waits, so sharing does not stop")
                        Text("Keep \(SystemPath.text(.assistiveTouch)) on and \(SystemPath.text(.dwell)) off")
                        Text(SetupView.pasteHelp)
                        Text("If the pointer is off, press “Line up the pointer again”")
                    }
                } header: { heading("02  test", "Check") } footer: {
                    Text("The board opens the Battery screen in Settings to check that everything works.").foregroundStyle(Theme.ink2)
                }
                options
                Section {
                    Text("While the screen is shared, each operation Muse asks for sends Muse the text read from the screen afterwards. When Muse asks, a picture of the screen goes too. Pictures sent may stay with Muse (the last one is also kept as a file on Muse's VM). No video is sent.")
                    Text("While MuseDive is prepared and the board is connected, Muse can tap, swipe, type and open apps. Pressing “Stop” or turning the board off stops it.")
                    Text("Muse can also press send and buy buttons. Nothing stops that automatically.")
                    Text("Anyone who can talk to the same Muse can operate this iPhone, from other devices too (the Muse app, Stack-chan).")
                    Text("Text the keyboard cannot type is pasted through the clipboard, which replaces what was on the clipboard.")
                    Text("The keyboard link has no authentication. While MuseDive waits, other apps on this iPhone can read the text about to be typed.")
                    AgentBubble.offered ? Text("Your voice goes to Muse and is not kept on this iPhone. While the avatar is out, the microphone stays open (the orange dot at the top of the screen).")
                        : Text("Your voice goes to Muse and is not kept on this iPhone.")
                } header: { heading("05  privacy", "What is seen and sent") }.font(.subheadline)
                Section {
                    if session.history.isEmpty { Text("Nothing yet").foregroundStyle(Theme.ink2) }
                    ForEach(session.history.prefix(20)) { RecordRow(record: $0) }
                } header: { heading("06  history", "Past operations") }
                Section { NavigationLink("Write and try steps", value: HomeRoute.planEditor) } header: { heading("07  developer", "For developers") }
                Section {
                    let info = Bundle.main.infoDictionary
                    Text(verbatim: "\(AppName.full) \(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))")
                    Text(MuseLinkView.nameNotice)
                } header: { heading("08  about", "About this app") }
            }.listRowBackground(Theme.surface).listRowSeparatorTint(Theme.hairline)
        }
        .listStyle(.insetGrouped).tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("Details")
    }

    @ViewBuilder private var options: some View {
        Section {
            Picker("How long to wait", selection: $session.waitSeconds) {
                Text("90 s").tag(90)
                Text("10 min").tag(600)
                Text("Until stopped").tag(0)
            }
            Toggle("Take instructions from Muse", isOn: $session.listenToMuse).tint(Theme.signal)
            Toggle("Take instructions from the board", isOn: $session.listenToBoard).tint(Theme.signal)
            if hasBridge { Toggle("Take instructions from the linked service", isOn: $session.listenToBridge).tint(Theme.signal) }
        } header: { heading("03  wait", "How to wait") } footer: {
            Group {
                if AgentBubble.offered {
                    Text("While MuseDive waits, Muse can see this iPhone's screen and operate it. The round button only stops the conversation. When you are finished, press “Stop” in \(AppName.display). With “Take instructions from Muse” off, MuseDive does not connect to Muse by itself while waiting; once a conversation or the avatar connects, Muse can operate.")
                } else {
                    Text("While MuseDive waits, Muse can see this iPhone's screen and operate it. The round button only stops the conversation. When you are finished, press “Stop” in \(AppName.display). With “Take instructions from Muse” off, MuseDive does not connect to Muse by itself while waiting; once a conversation connects, Muse can operate.")
                }
            }.foregroundStyle(Theme.ink2)
        }.disabled(active)
        Section {
            NavigationLink(value: HomeRoute.setup) { LabeledContent { Text(verbatim: "\(progress.doneCount) / \(progress.total)") } label: { Text("Setup") } }
            NavigationLink("Connect Muse", value: HomeRoute.museLink)
            if hasBridge { NavigationLink("Linked service", value: HomeRoute.bridge) }
            Button {
                route = []
                session.recalibrate()
            } label: { ActionRow("Line up the pointer again") }.accessibilityIdentifier("recalibrate").disabled(active)
            Button(action: SetupWatcher.openSettings) { ActionRow("Open \(AppName.display) in Settings") }
        } header: { heading("04  setup", "Setup") }
    }

    private func heading(_ code: String, _ title: LocalizedStringKey) -> some View {
        SectionHeading(code: code, title: title)
    }

    private func status(_ name: LocalizedStringKey, _ ok: Bool, _ message: LocalizedStringKey, _ raw: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: Theme.Space.s) {
                LED(color: Theme.listen, lit: ok).accessibilityHidden(true)
                LabeledContent { Text(message).foregroundStyle(Theme.ink2) } label: { Text(name) }.font(.subheadline)
            }
            if let raw { Text(raw).font(Theme.Typography.raw).foregroundStyle(Theme.ink2) }
        }
    }
}
#endif
