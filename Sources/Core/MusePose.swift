struct MusePose {
    enum Mode: UInt32, CaseIterable {
        case boot, idle, listening, thinking, speaking, error, off
    }

    var mode: Mode
    var time: Double
    var modeTime: Double
    var level: Double
    var happy: Double
    var working: Bool

    init(_ face: AgentFace, time: Double = 20, elapsed: Double = 3, happy: Double = 0) {
        mode = switch face.mood {
        case .sleepy: .off
        case .resting: .idle
        case .listening: .listening
        case .thinking: face.preparing ? .boot : .thinking
        case .working: .thinking
        case .speaking: .speaking
        }
        if face.result == false { mode = .error }
        if face.result == true && mode == .off { mode = .idle }
        self.time = time
        // Skip the gadget's shutdown wave when the phone is simply unprepared.
        modeTime = elapsed + (mode == .off ? 2 : 0)
        level = mode == .listening ? face.ring : mode == .speaking ? face.mouthOpen : 0
        self.happy = happy
        working = mode == .thinking && face.mood == .working
    }
}

struct MuseClock {
    private var mode: MusePose.Mode?
    private var since = 0.0
    private var pulse = -Double.infinity
    private var lastResult = -Double.infinity
    private var previous: MusePose?

    func hasFrame(at time: Double) -> Bool {
        guard let previous else { return false }
        return Int(previous.time * 25) == Int(time * 25)
    }

    mutating func tap(at time: Double) { pulse = time }

    mutating func pose(_ face: AgentFace, at time: Double) -> MusePose {
        if hasFrame(at: time), let previous { return previous }
        if face.result == true, let id = face.resultID, id > lastResult {
            lastResult = id
            pulse = time
        }
        var pose = MusePose(face, time: time, elapsed: 0, happy: max(0, 1 - (time - pulse) / 0.9))
        if mode != pose.mode {
            mode = pose.mode
            since = time
        }
        pose.modeTime += time - since
        previous = pose
        return pose
    }
}

extension MusePose {
    /// The displays follow the pilot's phase, except that a floating agent at rest shows whether it can start a talk,
    /// as its caption does: asleep until prepared here.
    static func followsPhase(talking: Bool, bubbleOut: Bool, pilotBusy: Bool) -> Bool {
        !talking && (!bubbleOut || pilotBusy)
    }
}
