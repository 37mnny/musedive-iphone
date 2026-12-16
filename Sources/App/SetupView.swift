#if !LAB_PAD
import SwiftUI
import AppIntents

struct SetupActions {
    var openMuseLink, requestPermissions, openAppSettings: () -> Void
}

struct SetupView: View {
    @Environment(\.dynamicTypeSize) private var type
    let progress: SetupProgress
    var boardName = ""
    let actions: SetupActions

    static var pasteHelp: String {
        let path = SystemPath.japanese ? "設定 › アプリ › そのアプリ › ほかの App からペースト" : "Settings › Apps › the app › Paste from Other Apps"
        return "文字を貼るアプリ（メモ・LINE など）ごとに、\(path) を「許可」にします。"
    }

    var body: some View {
        GeometryReader { bounds in
            checklist.clipped()
                .overlay(alignment: .bottom) { Color.clear.frame(height: 0).scrollBoundary(Theme.paper) }
                .padding(.bottom, bounds.reservedBottom)
        }
        .background(Theme.paper)
        .navigationTitle("はじめの設定")
    }

    private var checklist: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                let intro = type.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 16)) : AnyLayout(HStackLayout(spacing: 16))
                intro {
                    FaceView(face: HomeStage.face(for: progress.allDone ? .ready : .idle), size: Theme.Size.setupFace, still: true)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    VStack(alignment: .leading, spacing: 8) {
                        Text("setup \(progress.doneCount)/\(progress.total)").font(Theme.mono)
                        HStack(spacing: 8) {
                            ForEach(SetupProgress.Item.allCases, id: \.self) { item in
                                LED(color: Theme.listen, lit: progress.done(item))
                            }
                        }.accessibilityHidden(true)
                        Text("\(AppName.full) は、Muse がこの iPhone を見て操作するための道具です。済んだものから ✓ が付きます。")
                            .font(.subheadline)
                    }
                }
                row(.muse, "Muse とつなぐ", "話しかけた声を受け取り、操作を決める相手です。") {
                    Button(progress.musePaired ? "確かめる" : "つなぐ", action: actions.openMuseLink)
                }
                row(.cardputer, "Cardputer をつなぐ", "Muse の手になる小さな機械です。電源を入れて、\(SystemPath.text(.bluetooth)) で基板の名前（CardputerAdv・MuseGadget・StackChan など）を選んでください。「準備して待機する」で一度つながると ✓ が付きます。") {
                    if !boardName.isEmpty { Text(boardName).font(.footnote) }
                }
                row(.assistiveTouch, "AssistiveTouch をオンにする", "iPhone では、AssistiveTouch がオンの時だけポインタが動きます。\(SystemPath.text(.assistiveTouch)) をオンにします。くわしく › クリックテストが成功するか、Muse の操作でポインタが動くと ✓ が付きます。同じ画面の「\(SystemPath.name(.dwell))」はオフのままにしてください。") { EmptyView() }
                row(.permissions, "マイク・知らせ・ライブアクティビティ", "声を Muse に届け、操作がおわった時に一度だけ知らせます。声はこの iPhone に保存しません。丸ボタンで話すには \(SystemPath.text(.appLiveActivities)) をオンにしてください。") {
                    if progress.microphone == .unknown || progress.notifications == .unknown {
                        Button("許可する", action: actions.requestPermissions)
                    }
                    if progress.microphone == .denied || progress.notifications == .denied || !progress.liveActivities {
                        Button("設定を開く", action: actions.openAppSettings)
                    }
                }
                row(.roundButton, "丸ボタンを用意する", "ショートカット「話しかける」を \(SystemPath.text(.singleTap)) に割り当てると、どのアプリからでも押すだけで話せます。一度使うと ✓ が付きます。コントロールセンターにも「ショートカットを実行」で「話しかける」を選んで置けます。") {
                    ShortcutsLink()
                }
                row(.keyboard, "日本語を打てるようにする（おすすめ）", "Muse が日本語を打つ時に、アプリを行き来しないで済みます。\(SystemPath.text(.appKeyboards)) で \(AppName.display) と「フルアクセスを許可」をオンにしてください。\(Self.pasteHelp)一度使うと ✓ が付きます。") {
                    Button("設定を開く", action: actions.openAppSettings)
                }

                Text("準備ができたら、最初の画面で「準備して待機する」を押してください。うまくいかない時は、くわしく › うまくいかない時 を見てください。")
            }
            .padding(16)
        }
        .foregroundStyle(Theme.ink)
    }

    private func row<Control: View>(_ item: SetupProgress.Item, _ title: String, _ detail: String,
                                    @ViewBuilder control: () -> Control) -> some View {
        let index = SetupProgress.Item.allCases.firstIndex(of: item)!
        let label = ["muse", "board", "touch", "voice", "keys", "keyboard"][index]
        let done = progress.done(item)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("0\(index + 1)").font(Theme.mono).padding(.horizontal, 5).padding(.vertical, 2)
                    .foregroundStyle(Theme.paper).background(Theme.ink, in: RoundedRectangle(cornerRadius: 4))
                Text(label).font(Theme.mono).lineLimit(1).minimumScaleFactor(0.65).foregroundStyle(Theme.ink2)
                Spacer()
                if done { Text("✓").font(Theme.mono).accessibilityHidden(true) }
                LED(color: Theme.listen, lit: done).accessibilityElement().accessibilityLabel(done ? "設定済み" : "未設定")
            }
            Text(title).font(.headline)
            Text(detail).font(.footnote).foregroundStyle(Theme.ink2)
            VStack(alignment: .trailing) { control() }.frame(maxWidth: .infinity, alignment: .trailing)
                .buttonStyle(InstrumentKey()).font(.subheadline.bold())
        }.module()
    }
}
#endif
