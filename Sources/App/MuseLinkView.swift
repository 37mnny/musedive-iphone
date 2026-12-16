#if !LAB_PAD
import SwiftUI

extension MuseBridge {
    var summaryText: String {
        connected ? "つながっています" : paired ? "待機中と会話中だけつながります" : "まだつないでいません"
    }
}

struct MuseLinkView: View {
    static let nameNotice = "Muse の側では、この iPhone は「\(MuseBridge.displayName)」という名前で見えます。"
    @ObservedObject var muse: MuseBridge
    /// Waiting or at work: the link may be looked at but not undone or replaced until "止める".
    let busy: Bool
    @State private var pairingJSON = ""
    @State private var problem: String?
    @State private var confirmCall = false
    @State private var confirmForget = false

    var body: some View {
        Form {
            Group {
                Section {
                    Text(muse.summaryText)
                    DisclosureGroup("くわしく") {
                        Group {
                            Text(muse.status)
                            if !muse.nodeId.isEmpty { Text("Node ID: \(muse.nodeId)") }
                            if !muse.lastCommand.isEmpty { Text("最後のコマンド: \(muse.lastCommand)") }
                        }.font(Theme.Typography.raw).foregroundStyle(Theme.ink2)
                    }
                } header: { Text("01  status   いまの様子").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) }
                Section {
                    if muse.paired {
                        Button { muse.connect() } label: { ActionRow("つながるか確かめる") }
                        Group {
                            Button("連携を解除…", role: .destructive) { confirmForget = true }
                            DisclosureGroup("連携情報を貼り付け直す") { editor }
                        }.disabled(busy || muse.probingCall)
                    } else { editor.disabled(busy) }
                } header: {
                    if !muse.paired { Text("02  link   連携情報を取り込む").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) }
                } footer: { Text(busy ? "「止める」を押すまで、解除や連携情報の取り込みはできません。\n" + Self.nameNotice : Self.nameNotice).foregroundStyle(Theme.ink2) }
                Section {
                    Button {
                        confirmCall = true
                    } label: {
                        if muse.probingCall { ProgressView("通話を確認中…") }
                        else { ActionRow("Muse の通話が使えるか確かめる") }
                    }
                    .disabled(!muse.paired || busy || muse.probingCall)
                    .confirmationDialog("ほかの端末で Muse と通話中だと、その通話は切れます。確かめますか？", isPresented: $confirmCall, titleVisibility: .visible) {
                        Button("確かめる") { Task { _ = await muse.probeCall() } }
                        Button("やめる", role: .cancel) {}
                    }
                    if let callResult = muse.lastCallProbe { Text(callResult.text).font(.footnote) }
                } header: {
                    Text("03  call   通話（ためし）").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil)
                } footer: {
                    Text("ほかの端末で Muse と通話中だと、その通話は切れます。声や画面は送らず、通話が始まったらすぐに切ります。").foregroundStyle(Theme.ink2)
                }
            }.listRowBackground(Theme.surface)
        }
        .navigationTitle("Muse とつなぐ")
        .tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .confirmationDialog("解除すると、連携情報をもう一度取り込むまで Muse から使えません", isPresented: $confirmForget, titleVisibility: .visible) {
            Button("解除する", role: .destructive) { muse.forget() }
            Button("やめる", role: .cancel) {}
        }
    }

    @ViewBuilder private var editor: some View {
        Text("Mac の Scripts/muse-pair.sh で作った連携情報を、Scripts/device.sh muse-stage でこの iPhone に入れるのがいちばん簡単です。ここに JSON を貼り付けても取り込めます。")
            .font(.footnote)
        TextEditor(text: $pairingJSON).font(Theme.Typography.raw).frame(minHeight: 110)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
        if let problem { Text(problem).font(.caption).foregroundStyle(Theme.caution) }
        Button("取り込む") {
            problem = muse.importPairingJSON(pairingJSON)
            if problem == nil { pairingJSON = "" }
        }.disabled(pairingJSON.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
    }
}
#endif
