import Foundation

/// Where one spoken turn is ("Talk"): shared by the in-app button, the shortcut and the floating agent.
enum TalkPhase: String, Codable, Sendable, CaseIterable {
    case idle
    case preparing
    case listening
    case sending
    case thinking
    case answering

    func activityFace(meter: Int?) -> AgentFace {
        // ActivityKit can hold a frame indefinitely. At 1 s the eyes are open and speech is at peak mouth opening.
        AgentFace.at(1, phase: self, ready: true, speaking: self == .answering, level: Double(meter ?? 0) / 4)
    }
}

/// What the floating agent looks like at one moment. Pure, so the animation rules are tested on the Mac; the app
/// only paints it.
struct AgentFace: Equatable, Sendable {
    enum Mood: Equatable, Sendable {
        /// Not ready (not prepared, or the microphone was closed by a call): Adv Pilot has to be opened first.
        case sleepy
        case resting
        case listening
        case thinking
        case working
        case speaking
    }

    var mood: Mood
    /// 0 closed ... 1 wide open.
    var eyeOpen: Double
    /// 0 closed ... 1 wide open.
    var mouthOpen: Double
    /// The ring around the face: the microphone level while listening, a full ring while working, or the busy arc position.
    var ring: Double
    /// Fixed short words only: the window is in the screen the pilot reads, so a reply's words there could be taken
    /// for a button to press, and the app's own name for the app being in front.
    var caption: String
    var preparing = false
    var result: Bool?
    var resultID: Double?

    static let working = AgentFace(mood: .working, eyeOpen: 1, mouthOpen: 0.1, ring: 1, caption: String(localized: "Working"))

    // No button's label even without the symbol: the pilot drops symbols at a label's edges (withoutEdgeSymbols).
    static func resultCaption(ok: Bool) -> String {
        ok ? resultCaptions.ok : resultCaptions.failed
    }
    private static let resultCaptions = (ok: String(localized: "All set ✓"), failed: String(localized: "It stopped ✕"))

    // Looked up once: a face is made for every frame, and iOS restarts the app when its language changes.
    private enum Caption {
        static let answering = String(localized: "Answering")
        static let talk = String(localized: "Press ⏸ to talk")
        static let needsApp = String(localized: "Go to the app")
        static let preparing = String(localized: "Preparing")
        static let listening = String(localized: "Listening (⏸ sends)")
        static let sending = String(localized: "Sending")
        static let thinking = String(localized: "Thinking")
    }

    /// One blink every `blinkEvery` seconds, eyes shut for `blinkLength` of it.
    static let blinkEvery = 4.0
    static let blinkLength = 0.15
    /// Mouth flaps per second while the reply is read out (about the syllable rate of brisk Japanese).
    static let speakingFlaps = 4.5

    static func at(_ time: Double, phase: TalkPhase, ready: Bool, speaking: Bool, level: Double) -> AgentFace {
        let blinking = time.truncatingRemainder(dividingBy: blinkEvery) < blinkLength
        let open = blinking ? 0.1 : 1.0
        let turn = time.truncatingRemainder(dividingBy: 1.5) / 1.5
        if speaking || phase == .answering {
            let flap = speaking ? abs(sin(time * .pi * speakingFlaps)) : 0
            return AgentFace(mood: .speaking, eyeOpen: open, mouthOpen: 0.2 + 0.7 * flap, ring: 0, caption: Caption.answering)
        }
        switch phase {
        case .idle:
            return ready
                ? AgentFace(mood: .resting, eyeOpen: open, mouthOpen: 0.1, ring: 0, caption: Caption.talk)
                : AgentFace(mood: .sleepy, eyeOpen: 0.35, mouthOpen: 0.05, ring: 0, caption: Caption.needsApp)
        case .preparing:
            return AgentFace(mood: .thinking, eyeOpen: open, mouthOpen: 0.05, ring: turn, caption: Caption.preparing, preparing: true)
        case .listening:
            return AgentFace(mood: .listening, eyeOpen: 1, mouthOpen: 0.15, ring: min(1, max(0, level)),
                             caption: Caption.listening)
        case .sending, .thinking:
            return AgentFace(mood: .thinking, eyeOpen: open, mouthOpen: 0.05, ring: turn,
                             caption: phase == .sending ? Caption.sending : Caption.thinking)
        case .answering:
            return AgentFace(mood: .speaking, eyeOpen: open, mouthOpen: 0.2, ring: 0, caption: Caption.answering)
        }
    }
}

/// The floating agent's one button is the picture-in-picture window's play/pause, which always shows ⏸ (AgentBubble).
/// What a press means follows the turn.
enum AgentPress: Equatable, Sendable {
    /// Start a turn (preparing first when the app is on screen).
    case talk
    /// End the listening now and send what was said.
    case send
    /// Stop the turn: no more listening or reading out.
    case stop
    /// Not prepared: preparing needs Adv Pilot in front (the screen-sharing sheet) and the window out of the way
    /// (the pointer adjustment clicks all over the screen), so it is never started from the window.
    case needsApp
    /// The pilot is moving the pointer for Muse: the press may be Muse's own click landing on the window.
    case wait

    static func on(_ phase: TalkPhase, ready: Bool, pilotAtWork: Bool) -> AgentPress {
        switch phase {
        case .idle: pilotAtWork ? .wait : ready ? .talk : .needsApp
        case .listening: .send
        case .preparing, .sending, .thinking, .answering: .stop
        }
    }
}

enum AgentShortcut: Equatable, Sendable {
    case show
    case press(AgentPress)

    static func on(_ phase: TalkPhase, active: Bool, floating: Bool, ready: Bool, pilotAtWork: Bool) -> AgentShortcut {
        guard active, floating else { return .show }
        return .press(AgentPress.on(phase, ready: ready, pilotAtWork: pilotAtWork))
    }
}
