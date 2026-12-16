struct WorkCue {
    enum Event: Equatable {
        case began
        case finished(ok: Bool)
    }

    enum Overlay: Equatable {
        case working
        case result(ok: Bool)
    }

    // Muse thinks a few seconds between two tool calls: shorter splits one job in two, longer delays the result.
    static let quietSeconds = 6.0
    // Muse usually calls a tool within 1–2 s of announcing it. After 2.5 s without a call,
    // treat the reply as the answer (safe range about 1.5–4 s).
    static let replyGrace = 2.5
    // Bound the silence if Muse never returns a reply after its last command.
    static let longestWait = 30.0
    // Keep the result readable for a glance before restoring the turn caption.
    static let resultSeconds = 3.0
    // Muse's own sentence takes longer to read than the mark.
    static let replySeconds = 6.0

    private var working = false
    private var lastReply: Double?
    private var replies: [String] = []
    private var lastEnd: (time: Double, ok: Bool)?
    private(set) var resultUntil: Double?
    /// What Muse said after its last job, shown with the result instead of the plain mark (nil: it said nothing).
    private(set) var finishReply: String?

    mutating func begin(at time: Double) -> Event? {
        forgetReplies()
        guard !working else { return nil }
        working = true
        lastEnd = nil
        resultUntil = nil
        finishReply = nil
        return .began
    }

    mutating func end(at time: Double, ok: Bool) {
        lastEnd = (time, ok)
        forgetReplies()
    }

    /// Muse called something other than a phone job (camera.capture): it is still at work, so a reply before this
    /// call was not its answer.
    mutating func invoked() { forgetReplies() }

    mutating func replied(at time: Double, text: String? = nil) {
        guard working, let lastEnd, time > lastEnd.time else { return }
        lastReply = time
        if let text { replies.append(text) }
    }

    private mutating func forgetReplies() {
        lastReply = nil
        replies = []
    }

    mutating func check(at time: Double, commandsAtWork: Int, phase: TalkPhase) -> Event? {
        guard working, commandsAtWork == 0, let lastEnd else { return nil }
        if let lastReply {
            guard time - lastReply >= Self.replyGrace else { return nil }
        } else {
            let quiet = time - lastEnd.time
            let waiting = phase == .sending || phase == .thinking || phase == .answering
            guard quiet >= Self.quietSeconds, !waiting || quiet >= Self.longestWait else { return nil }
        }
        return turnEnded(at: time, commandsAtWork: commandsAtWork)
    }

    mutating func turnEnded(at time: Double, commandsAtWork: Int) -> Event? {
        guard working, commandsAtWork == 0, let lastEnd,
              lastReply != nil || time - lastEnd.time >= Self.quietSeconds else { return nil }
        working = false
        finishReply = replies.isEmpty ? nil : replies.joined(separator: "\n")
        resultUntil = time + (finishReply == nil ? Self.resultSeconds : Self.replySeconds)
        return .finished(ok: lastEnd.ok)
    }

    func overlay(at time: Double) -> Overlay? {
        if working { return .working }
        guard let resultUntil, time < resultUntil, let lastEnd else { return nil }
        return .result(ok: lastEnd.ok)
    }

    static func heard(from: TalkPhase, to: TalkPhase) -> Bool {
        from == .sending && to == .thinking
    }

    /// A turn records from .preparing on: the start tone's lead is already part of the recording.
    static func maySound(during phase: TalkPhase) -> Bool {
        phase != .preparing && phase != .listening
    }

    /// Listening and preparing keep their own face: the user is starting the next instruction.
    static func face(_ base: AgentFace, overlay: Overlay?, phase: TalkPhase) -> AgentFace {
        guard phase != .listening, phase != .preparing, let overlay else { return base }
        switch overlay {
        case .working:
            return .working
        case .result(let ok):
            var face = base
            face.caption = AgentFace.resultCaption(ok: ok)
            face.result = ok
            return face
        }
    }
}
