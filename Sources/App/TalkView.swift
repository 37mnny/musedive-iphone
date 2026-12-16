#if !LAB_PAD
import SwiftUI

struct TalkView: View {
    @ObservedObject var session: PilotSession
    @ObservedObject var talker: TalkController

    private var detail: String {
        if talker.state == .preparing, case .preparing(let step) = session.phase { return step }
        return talker.status
    }

    private var canStopAll: Bool {
        guard talker.state != .preparing else { return false }
        switch session.phase {
        case .ready, .waiting, .running: return true
        default: return false
        }
    }

    var body: some View {
        TalkStage(snapshot: .init(phase: talker.state, detail: detail, heard: talker.heard,
                                  reply: talker.reply, level: talker.level, canStopAll: canStopAll, face: session.displayFace),
                  actions: .init(talk: { talker.talk() }, cancel: talker.cancel, stopAll: {
                      talker.cancel()
                      session.stop()
                  }))
    }
}

struct TalkSnapshot {
    var phase: TalkPhase
    var detail, heard, reply: String
    var level: Double
    var canStopAll: Bool
    var face: AgentFace?
}

struct TalkActions {
    var talk, cancel, stopAll: () -> Void
}

struct TalkStage: View {
    let snapshot: TalkSnapshot
    let actions: TalkActions
    @Environment(\.dynamicTypeSize) private var type
    private var listening: Bool { snapshot.phase == .listening }
    private var stopAllNote: String { String(localized: "Also stops screen sharing and waiting for Muse") }

    var body: some View {
        GeometryReader { bounds in
            let transcript = !snapshot.heard.isEmpty || !snapshot.reply.isEmpty
            let fraction = type.isAccessibilitySize ? 0.15 : transcript ? 0.29 : 0.38
            ScrollView {
                VStack(spacing: type.isAccessibilitySize || transcript ? 8 : 16) {
                    let face = snapshot.face ?? AgentFace.at(1, phase: snapshot.phase, ready: true,
                                                             speaking: snapshot.phase == .answering, level: snapshot.level)
                    FaceView(face: face, size: min(bounds.size.width - 48, bounds.size.height * fraction))
                    DisplayStrip(face: face)
                    Text(snapshot.phase.title).font(Theme.Typography.talkTitle).lineLimit(1).minimumScaleFactor(0.55)
                        .accessibilityIdentifier("talk-phase")
                    Text(snapshot.phase.inAppDetail(snapshot.detail)).font(Theme.Typography.talkDetail).foregroundStyle(.white.opacity(0.75))
                        .accessibilityIdentifier("talk-status")
                    if !snapshot.heard.isEmpty {
                        Text("“\(snapshot.heard)”").font(.callout).foregroundStyle(.white.opacity(0.6))
                    }
                    if !snapshot.reply.isEmpty { Text(snapshot.reply).font(Theme.Typography.talkReply) }
                    // At the largest sizes the fixed band would cover most of the screen; the note scrolls instead.
                    if snapshot.canStopAll && type.isAccessibilitySize { Text(stopAllNote).font(.caption) }
                }
                .frame(maxWidth: .infinity).padding(Theme.Space.xl)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 8) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) { buttons }.fixedSize()
                        VStack { buttons }
                    }
                    .font(.headline)
                    if snapshot.canStopAll {
                        legend("stop all")
                        Button("Stop everything", action: actions.stopAll)
                            .buttonStyle(InstrumentKey()).font(.footnote)
                            .frame(minHeight: Theme.Size.tap).accessibilityIdentifier("talk-stop-all")
                        if !type.isAccessibilitySize { Text(stopAllNote).font(.caption) }
                    }
                }
                .padding(12).frame(maxWidth: .infinity)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                .padding(.horizontal, 16)
                .padding(.top, 8).background(Theme.night)
                .scrollBoundary(Theme.night)
            }
            .clipped().padding(.bottom, bounds.reservedBottom)
        }
        .multilineTextAlignment(.center).foregroundStyle(.white)
        .background(Theme.night.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .accessibilityAddTraits(.isModal)
    }

    private func legend(_ text: String) -> some View {
        // The Japanese keys scale fully. Keep their duplicate legends short enough to leave the phase visible.
        Text(text).font(Theme.mono).dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .foregroundStyle(Theme.ink2).accessibilityHidden(true)
    }

    @ViewBuilder private var buttons: some View {
        if listening {
            VStack(spacing: 4) {
                legend("cancel")
                Button(action: actions.cancel) { Text("End").frame(minHeight: 36) }
                    .buttonStyle(InstrumentKey()).accessibilityIdentifier("talk-cancel")
            }
        }
        VStack(spacing: 4) {
            legend(listening ? "send" : "cancel")
            Button(action: actions.talk) {
                if type.isAccessibilitySize {
                    Text(listening ? "Send now" : "End").lineLimit(1).minimumScaleFactor(0.75)
                } else {
                    Label(listening ? "Send now" : "End", systemImage: listening ? "arrow.up" : "xmark")
                        .frame(minWidth: 106, minHeight: 36)
                }
            }
            .buttonStyle(InstrumentKey(fill: listening ? Theme.hero : Theme.stop))
            .accessibilityIdentifier("talk-action")
        }
    }
}
#endif
