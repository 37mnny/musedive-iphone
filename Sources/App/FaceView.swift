#if !LAB_PAD
import SwiftUI

@MainActor
final class MuseDisplay {
    static let shared = MuseDisplay()
    private var clock = MuseClock()
    private let start = CACurrentMediaTime()
    weak var session: PilotSession?
    private var last: (face: AgentFace, image: CGImage)?
    var time: Double { CACurrentMediaTime() - start }

    func tap() { clock.tap(at: time) }

    func live(_ fallback: @autoclosure () -> AgentFace) -> (face: AgentFace, image: CGImage) {
        let now = time
        if clock.hasFrame(at: now), let last { return last }
        let face = session?.displayFace ?? fallback()
        // The pilot finds the pointer by comparing screen frames (PilotSession.screenInUse): hold a calm still meanwhile.
        if session?.screenInUse == true { return (face, AgentFacePainter.still(face)) }
        var native = clock.pose(face, at: now).native
        live_render(&native)
        let frame = (face, AgentFacePainter.bitmap(live_cell))
        last = frame
        return frame
    }
}

extension PilotSession {
    var displayFace: AgentFace {
        let talk = AgentFace.at(MuseDisplay.shared.time, phase: talker.state,
                                ready: talker.preparedHere && talker.micOpen, speaking: talker.speaking, level: talker.level)
        var turn = talk
        if MusePose.followsPhase(talking: talker.state != .idle || talker.speaking, bubbleOut: bubble.active,
                                 pilotBusy: phase != .idle && phase != .ready && phase != .waiting) {
            turn = HomeStage.face(for: phase)
            turn.caption = talk.caption
        }
        var face = WorkCue.face(turn, overlay: workSignal.overlay, phase: talker.state)
        if face.result != nil { face.resultID = workSignal.resultID }
        if face.mood == .working { face.ring = stepProgress }
        return face
    }
}

struct FaceView: View {
    let face: AgentFace
    let size: CGFloat
    var still = false
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.displayScale) private var scale
    @State private var visible = false

    var body: some View {
        let pixels = max(1, floor(size * scale / 64))
        let side = pixels * 64 / scale
        TimelineView(.animation(minimumInterval: 0.04, paused: still || reduce || !visible || phase != .active)) { _ in
            let frame = still || reduce ? AgentFacePainter.still(face) : MuseDisplay.shared.live(face).image
            Image(decorative: frame, scale: 1).interpolation(.none).resizable()
        }
        .frame(width: side, height: side)
        .overlay {
            if pixels >= 3 {
                Canvas { context, bounds in
                    var grid = Path()
                    for i in 1..<64 {
                        let x = (CGFloat(i) * pixels + 0.5) / scale
                        grid.move(to: CGPoint(x: x, y: 0))
                        grid.addLine(to: CGPoint(x: x, y: bounds.height))
                        grid.move(to: CGPoint(x: 0, y: x))
                        grid.addLine(to: CGPoint(x: bounds.width, y: x))
                    }
                    context.stroke(grid, with: .color(.black.opacity(0.14)), lineWidth: 1 / scale)
                }
            }
        }
        .frame(width: size, height: size).background(.black)
        .onScrollVisibilityChange(threshold: 0.01) { visible = $0 }
        .accessibilityHidden(true)
    }
}

struct DisplayStrip: View {
    let face: AgentFace
    var expiry: String?
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.scenePhase) private var phase
    @Environment(\.dynamicTypeSize) private var type
    private var pose: MusePose { MusePose(face) }
    private var color: Color { Color(cgColor: pose.accent) }

    var body: some View {
        Group {
            if type.isAccessibilitySize {
                VStack(spacing: 8) {
                    HStack(spacing: 8) { mode; Spacer(minLength: 0); meter }
                    legend.frame(maxWidth: .infinity, alignment: .trailing)
                }
            } else {
                HStack(spacing: 8) {
                    mode
                    Spacer(minLength: 0)
                    meter
                    Spacer(minLength: 0)
                    legend
                }
            }
        }
        .minimumScaleFactor(0.45)
        .font(Theme.mono).monospacedDigit().foregroundStyle(.white).lineLimit(1)
        .accessibilityHidden(true)
    }

    private var mode: some View {
        HStack(spacing: 8) {
            LED(color: color, lit: pose.mode != .off)
            Text(pose.working ? "working" : String(describing: pose.mode))
        }
    }

    private var legend: some View {
        Text(verbatim: expiry.map { "until \($0)" } ?? "muse").foregroundStyle(.white.opacity(0.75))
    }

    private var meter: some View {
        let chase = pose.mode == .thinking && !pose.working && !reduce && phase == .active
            && MuseDisplay.shared.session?.screenInUse != true
        let level = pose.working ? face.ring : pose.level
        let count = reduce && !pose.working ? (pose.mode == .off ? 0 : 1) : Int((level * 8).rounded())
        return TimelineView(.animation(minimumInterval: 0.22, paused: !chase)) { context in
            let cursor = Int(context.date.timeIntervalSinceReferenceDate / 0.22) % 8
            HStack(spacing: 3) {
                ForEach(0..<8) { i in
                    let lit = chase ? i == cursor : i < count
                    RoundedRectangle(cornerRadius: 1)
                        .fill(lit ? color : Color.white.opacity(0.23))
                        .frame(width: 5, height: 9)
                        .shadow(color: lit ? color.opacity(0.6) : .clear, radius: 3)
                }
            }
        }
        .frame(width: 61, height: 10).accessibilityHidden(true)
    }
}

extension GeometryProxy {
    var reservedBottom: CGFloat {
        let height = size.height + safeAreaInsets.top + safeAreaInsets.bottom
        return max(0, Theme.bottomReserve * height - safeAreaInsets.bottom)
    }
}
#endif
