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
                    status("Cardputer", link.hid, link.hid ? "つながっています" : "つながっていません", link.label)
                    status("画面の共有", screen.isSharing, screen.isSharing ? "共有しています" : "共有していません", screen.message)
                    status("ポインタ合わせ", session.calibration != nil, session.calibration == nil ? "まだです" : "合っています")
                    status("Muse", muse.connected, muse.summaryText, muse.status)
                    status("キーボード", keyboard.extensionSeen, keyboard.extensionSeen ? "使えます" : "まだ使っていません", keyboard.lastStatus)
                } header: { heading("01  status   いまの様子") } footer: { Text("小さい文字は、うまく動かない時の手がかりです。").foregroundStyle(Theme.ink2) }
                Section {
                    NavigationLink("クリックテスト", value: HomeRoute.clickTest).disabled(active)
                    Button {
                        route = []
                        session.runLocally(PilotSession.batteryPlan)
                    } label: { ActionRow("バッテリー画面を開く") }.accessibilityIdentifier("run-battery").disabled(active)
                    DisclosureGroup("うまくいかない時") {
                        Text("iPhone は縦向きで使います")
                        Text("自動ロックを長めにすると、待っている間に画面がロックされず、共有が止まりません")
                        Text("\(SystemPath.text(.assistiveTouch)) はオン、\(SystemPath.text(.dwell)) はオフにします")
                        Text(SetupView.pasteHelp)
                        Text("ポインタがずれる時は「ポインタを合わせ直す」を押します")
                    }
                } header: { heading("02  test   確かめる") } footer: {
                    Text("Cardputer で設定アプリのバッテリー画面を開いて、動きを確かめます。").foregroundStyle(Theme.ink2)
                }
                options
                Section {
                    Text("画面を共有している間、Muse の指示で操作するたびに、操作後の画面から読み取った文字を Muse に送ります。Muse が求めた時は画面の画像も送ります。送った画像は Muse の側に残ることがあります（最後の 1 枚は Muse の VM にファイルとしても置かれます）。動画は送りません。")
                    Text("準備が済んで Cardputer がつながっている間、Muse はタップ・スワイプ・文字入力・アプリを開くことができます。「止める」を押すか、Cardputer の電源を切ると止まります。")
                    Text("Muse は送信や購入のボタンも押せます。それを自動で止める仕組みはありません。")
                    Text("同じ Muse に話しかけられる人は、ほかの端末（Muse アプリやスタックチャン）からでもこの iPhone を操作できます。")
                    Text("キーボードで打てない時は、文字をクリップボードに入れて貼り付けます。その時、それまでのクリップボードの中身は消えます。")
                    Text("キーボードの連携には認証がありません。待機中は、同じ iPhone のほかのアプリが、これから入力する文字を読めます。")
                    Text("話しかけた声は Muse に送ります。この iPhone には残しません。" + (AgentBubble.offered ? "アバターを出している間はマイクが開いたままです（画面上部のオレンジの点）。" : ""))
                } header: { heading("05  privacy   見えるもの・送るもの") }.font(.subheadline)
                Section {
                    if session.history.isEmpty { Text("まだありません").foregroundStyle(Theme.ink2) }
                    ForEach(session.history.prefix(20)) { RecordRow(record: $0) }
                } header: { heading("06  history   これまでの操作") }
                Section { NavigationLink("手順を書いて試す", value: HomeRoute.planEditor) } header: { heading("07  developer   開発用") }
                Section {
                    let info = Bundle.main.infoDictionary
                    Text("\(AppName.full) \(info?["CFBundleShortVersionString"] as? String ?? "")（\(info?["CFBundleVersion"] as? String ?? "")）")
                    Text(MuseLinkView.nameNotice)
                } header: { heading("08  about   このアプリについて") }
            }.listRowBackground(Theme.surface).listRowSeparatorTint(Theme.hairline)
        }
        .listStyle(.insetGrouped).tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("くわしく")
    }

    @ViewBuilder private var options: some View {
        Section {
            Picker("待つ時間", selection: $session.waitSeconds) {
                Text("90 秒").tag(90)
                Text("10 分").tag(600)
                Text("止めるまで").tag(0)
            }
            Toggle("Muse の指示を受ける", isOn: $session.listenToMuse).tint(Theme.signal)
            Toggle("Cardputer からの指示を受ける", isOn: $session.listenToBoard).tint(Theme.signal)
            if hasBridge { Toggle("連携サービスの指示を受ける", isOn: $session.listenToBridge).tint(Theme.signal) }
        } header: { heading("03  wait   待ち方") } footer: {
            Text("待機中は、Muse がこの iPhone の画面を見て操作できます。丸ボタンで止まるのは会話だけです。使い終わったら、\(AppName.display) の「止める」を押してください。「Muse の指示を受ける」をオフにすると、待機中に自動でつなぎに行かなくなります。\(AgentBubble.offered ? "会話やアバター" : "会話")でつながれば、Muse は操作できます。").foregroundStyle(Theme.ink2)
        }.disabled(active)
        Section {
            NavigationLink(value: HomeRoute.setup) { LabeledContent("はじめの設定", value: "\(progress.doneCount) / \(progress.total)") }
            NavigationLink("Muse とつなぐ", value: HomeRoute.museLink)
            if hasBridge { NavigationLink("連携サービス", value: HomeRoute.bridge) }
            Button {
                route = []
                session.recalibrate()
            } label: { ActionRow("ポインタを合わせ直す") }.accessibilityIdentifier("recalibrate").disabled(active)
            Button(action: SetupWatcher.openSettings) { ActionRow("設定アプリで \(AppName.display) を開く") }
        } header: { heading("04  setup   設定") }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil)
    }

    private func status(_ name: String, _ ok: Bool, _ message: String, _ raw: String? = nil) -> some View {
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
