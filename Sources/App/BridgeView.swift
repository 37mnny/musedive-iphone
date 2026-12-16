#if !LAB_PAD
import SwiftUI

/// Pairing with the owner's instruction relay (the service a remote agent posts its request to).
@MainActor
struct BridgeView: View {
    @ObservedObject var bridge: RelayBridge
    /// Waiting or at work: the relay may be looked at but not unpaired until "止める".
    let busy: Bool
    @State private var gateway = ""
    @State private var code = ""
    @State private var confirmForget = false

    var body: some View {
        Form {
            Group {
                Section {
                    Text(bridge.label)
                    if bridge.connected {
                        Button("連携を解除…", role: .destructive) { confirmForget = true }.disabled(busy)
                    } else {
                        SecureField("接続キー", text: $gateway).textInputAutocapitalization(.never).autocorrectionDisabled()
                        SecureField("ワンタイムコード", text: $code).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button("つなぐ") {
                            let (key, once) = (gateway, code)
                            gateway = ""; code = ""
                            Task { await bridge.pair(gateway: key, code: once) }
                        }.disabled(gateway.isEmpty || code.isEmpty)
                    }
                } header: { Text("01  bridge").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) } footer: {
                    Text((busy ? "「止める」を押すまで、解除はできません。\n" : "") + "つないでいる間は、待機中だけ指示を取りに行きます。相手に返すのは「確認できた／できなかった／実行しなかった」の一語だけで、画面の内容は送りません。").foregroundStyle(Theme.ink2)
                }
            }.listRowBackground(Theme.surface)
        }
        .tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("連携サービス")
        .confirmationDialog("解除すると、もう一度つなぎ直す必要があります", isPresented: $confirmForget, titleVisibility: .visible) {
            Button("解除する", role: .destructive) { bridge.forget() }
            Button("やめる", role: .cancel) {}
        }
    }
}
#endif
