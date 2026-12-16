import ActivityKit
import SwiftUI
import WidgetKit

private extension TalkActivityAttributes.ContentState {
    var face: AgentFace {
        if let talkPhase { return talkPhase.activityFace(meter: meter) }
        var face = AgentFace.at(1, phase: .idle, ready: !symbol.hasPrefix("mic.slash"), speaking: false, level: 0)
        if face.mood != .sleepy { face.result = symbol.hasPrefix("checkmark") }
        return face
    }

    var tint: Color { Color(cgColor: MusePose(face).lamp) }
}

private struct TalkPortrait: View {
    let state: TalkActivityAttributes.ContentState
    let size: CGFloat
    @Environment(\.displayScale) private var scale

    var body: some View {
        let side = max(1, floor(size * scale / 64)) * 64 / scale
        Image(decorative: AgentFacePainter.still(state.face), scale: 1)
            .interpolation(.none).resizable().frame(width: side, height: side)
            .frame(width: max(size, side), height: max(size, side))
    }
}

private struct VoiceMeter: View {
    let level: Int

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(0..<4) { index in
                Capsule()
                    .fill(Color(cgColor: AgentFacePainter.Palette.listening).opacity(index < level ? 1 : 0.28))
                    .frame(width: 3, height: CGFloat(5 + index * 4))
            }
        }
        .accessibilityLabel("Microphone level")
        .accessibilityValue(Text(verbatim: "\(level) / 4"))
    }
}

struct TalkActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: TalkActivityAttributes.self) { context in
            let state = context.state
            HStack(spacing: 14) {
                TalkPortrait(state: state, size: 54).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    HStack {
                        Circle().fill(state.tint).frame(width: 6, height: 6)
                        Text(verbatim: "muse").font(.system(.caption, design: .monospaced))
                        if let level = state.meter { VoiceMeter(level: level) }
                    }
                    Text(state.phase).font(.title2.bold()).lineLimit(1).minimumScaleFactor(0.72)
                    if !state.line.isEmpty { Text(state.line).font(.subheadline).foregroundStyle(.white.opacity(0.8)).lineLimit(2) }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .foregroundStyle(.white)
            .activityBackgroundTint(Color(cgColor: AgentFacePainter.Palette.night))
            .activitySystemActionForegroundColor(.white)
        } dynamicIsland: { context in
            let state = context.state
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 4) {
                        TalkPortrait(state: state, size: 32).accessibilityHidden(true)
                        Circle().fill(state.tint).frame(width: 6, height: 6)
                        Text(verbatim: "muse").font(.system(.caption, design: .monospaced))
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    if let level = state.meter { VoiceMeter(level: level) }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(spacing: 5) {
                        Text(state.phase).font(.title2.bold()).foregroundStyle(.white)
                        if !state.line.isEmpty { Text(state.line).font(.subheadline).foregroundStyle(.white.opacity(0.8)).lineLimit(2) }
                    }
                    .multilineTextAlignment(.center)
                    .padding(.bottom, 6)
                }
            } compactLeading: {
                TalkPortrait(state: state, size: 22).accessibilityLabel(state.phase)
            } compactTrailing: {
                if let level = state.meter {
                    HStack(spacing: 3) {
                        Text("Speak").font(.caption2.bold())
                        VoiceMeter(level: level)
                    }.foregroundStyle(.white)
                } else {
                    Text(state.phase).font(.caption2.bold()).lineLimit(1).minimumScaleFactor(0.7)
                }
            } minimal: {
                TalkPortrait(state: state, size: 22).accessibilityLabel(state.phase)
            }
            .keylineTint(state.tint)
        }
    }
}

@main
struct AdvPilotWidgets: WidgetBundle {
    var body: some Widget { TalkActivityWidget() }
}
