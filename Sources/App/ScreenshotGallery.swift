#if DEBUG && !LAB_PAD
import SwiftUI

struct ScreenshotGallery: View {
    let name: String
    let session: PilotSession
    @State private var activity = TalkActivity()
    private let progress = SetupProgress(musePaired: true, cardputerSeen: true, assistiveTouch: true,
                                         microphone: .granted, notifications: .unknown, liveActivities: true)

    var body: some View {
        if name.hasPrefix("talk-") {
            TalkStage(snapshot: talk, actions: .init(talk: {}, cancel: {}, stopAll: {}))
        } else if name == "cover" {
            Cover().ignoresSafeArea()
        } else if name == "la-listening" {
            Text("Muse").task {
                if activity.begin() {
                    activity.show(.listening)
                    try? await Task.sleep(for: .milliseconds(1100))
                    activity.level(0.8)
                }
            }
        } else {
            NavigationStack {
                page.navigationBarTitleDisplayMode(.inline)
            }
            .overlay(alignment: .top) {
                if name == "home-result" { FinishToast(ok: true) }
            }
        }
    }

    @ViewBuilder private var page: some View {
        switch name {
        case "setup":
            SetupView(progress: progress, actions: .init(openMuseLink: {}, requestPermissions: {}, openAppSettings: {}))
        case "details": DetailsView(session: session, progress: progress, route: .constant([]))
        case "muse": MuseLinkView(muse: session.muse, busy: false)
        case "bridge": BridgeView(bridge: session.bridge, busy: false)
        case "plan": PlanEditorView(session: session, route: .constant([]))
        case "click-test": ClickTestView(session: session)
        default:
            HomeStage(snapshot: home, actions: .init(talk: {}, primary: {}, bubble: {}, prepareAgain: {}, openSetup: {}))
        }
    }

    private var home: HomeSnapshot {
        var shot = HomeSnapshot(face: HomeStage.face(for: .idle),
                                talkStatus: "顔に触れると Muse に話しかけられます。準備がまだなら先に済ませます",
                                phaseText: "停止中", note: session.note, bubbleStatus: AgentBubble.restingStatus)
        switch name {
        case "home-first": shot.hint = .museNotPaired
        case "home-failed":
            shot.noteIsProblem = true
            shot.note = "ポインタが画面に出ていません。\(SystemPath.text(.assistiveTouch)) をオンにしてから、もう一度押してください"
            shot.hint = .assistiveTouchOff
        case "home-preparing":
            shot.active = true
            shot.phaseText = "Cardputer とつないでいます"
            shot.face = HomeStage.face(for: .preparing(shot.phaseText))
        case "home-ready":
            shot.phaseText = "準備完了"
            shot.face = HomeStage.face(for: .ready)
            shot.note = "準備できました"
        case "home-waiting", "home-working", "home-result", "home-bubble":
            shot.active = true
            shot.phaseText = "指示を待っています"
            shot.expiry = "14:05:30"
            shot.note = "Muse がこの iPhone の画面を見て、操作できます。使い終わったら「止める」を押してください"
            shot.face = HomeStage.face(for: .waiting)
            if name == "home-working" {
                shot.face = .working
                shot.face.ring = 2.0 / 3
                shot.phaseText = "実行中 手順 2/3"
                shot.talkStatus = "Muse が答えました"
                shot.heard = "バッテリーの画面を開いて"
                shot.reply = "バッテリーの画面を開きます"
                shot.note = "実行中: タップ"
            }
            if name == "home-bubble" {
                shot.bubbleActive = true
                shot.bubbleStatus = AgentBubble.floatingStatus
            }
        default: break
        }
        return shot
    }

    private var talk: TalkSnapshot {
        let phase = TalkPhase(rawValue: String(name.dropFirst(5))) ?? .preparing
        let heard = phase == .thinking || phase == .answering ? "バッテリーの画面を開いて" : ""
        return TalkSnapshot(phase: phase, detail: phase == .preparing ? "ポインタが見えるか確かめています" : phase.hint,
                            heard: heard, reply: phase == .answering ? "バッテリーの画面を開きます" : "",
                            level: 0.65, canStopAll: phase != .preparing)
    }

    private struct Cover: UIViewRepresentable {
        func makeUIView(context: Context) -> UIView { PointerCalibrator.makeCover(reached: 2) }
        func updateUIView(_ uiView: UIView, context: Context) {}
    }
}
#endif
