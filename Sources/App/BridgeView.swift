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

    private static var howItWorks: String {
        String(localized: "While connected, MuseDive asks for instructions only while waiting. It answers with one word (checked / not checked / not run) and never sends what is on the screen.")
    }

    var body: some View {
        Form {
            Group {
                Section {
                    Text(bridge.label)
                    if bridge.connected {
                        Button("Unlink…", role: .destructive) { confirmForget = true }.disabled(busy)
                    } else {
                        SecureField("Connection key", text: $gateway).textInputAutocapitalization(.never).autocorrectionDisabled()
                        SecureField("One-time code", text: $code).textInputAutocapitalization(.never).autocorrectionDisabled()
                        Button("Connect") {
                            let (key, once) = (gateway, code)
                            gateway = ""; code = ""
                            Task { await bridge.pair(gateway: key, code: once) }
                        }.disabled(gateway.isEmpty || code.isEmpty)
                    }
                } header: { Text(verbatim: "01  bridge").font(Theme.mono).foregroundStyle(Theme.ink2).textCase(nil) } footer: {
                    Text(busy ? String(localized: "Until “Stop” is pressed, the link cannot be undone.") + "\n" + Self.howItWorks : Self.howItWorks).foregroundStyle(Theme.ink2)
                }
            }.listRowBackground(Theme.surface)
        }
        .tint(Theme.ink).scrollContentBackground(.hidden).background(Theme.paper)
        .navigationTitle("Linked service")
        .confirmationDialog("Once unlinked, it has to be connected again", isPresented: $confirmForget, titleVisibility: .visible) {
            Button("Unlink", role: .destructive) { bridge.forget() }
            Button("Not now", role: .cancel) {}
        }
    }
}
#endif
