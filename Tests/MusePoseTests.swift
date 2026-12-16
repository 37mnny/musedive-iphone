var clock = MuseClock()
func face(_ phase: TalkPhase, ready: Bool = true) -> AgentFace {
    AgentFace.at(1, phase: phase, ready: ready, speaking: phase == .answering, level: 0.65)
}
let off = clock.pose(face(.idle, ready: false), at: 1)
precondition(off.mode == .off && off.modeTime > 1.3)
precondition(clock.pose(face(.idle), at: 2).mode == .idle)
precondition(clock.pose(face(.preparing), at: 3).mode == .boot)
let listening = clock.pose(face(.listening), at: 4)
precondition(listening.mode == .listening && listening.level == 0.65 && listening.modeTime == 0)
precondition(clock.pose(face(.sending), at: 5).mode == .thinking)
precondition(clock.pose(face(.thinking), at: 6).modeTime == 1)
let busy = clock.pose(.working, at: 7)
precondition(busy.mode == .thinking && busy.working)
let speech = clock.pose(face(.answering), at: 8)
precondition(speech.mode == .speaking && speech.level == face(.answering).mouthOpen)
for ok in [true, false] {
    var result = WorkCue.face(face(.idle), overlay: .result(ok: ok), phase: .idle)
    result.resultID = 1
    let pose = clock.pose(result, at: ok ? 9 : 12)
    precondition(ok ? pose.happy > 0 : pose.mode == .error)
}
precondition(clock.pose(face(.idle), at: 15).mode == .idle)
var success = WorkCue.face(face(.idle), overlay: .result(ok: true), phase: .idle)
success.resultID = 2
precondition(clock.pose(success, at: 15.1).happy == 1)
precondition(clock.pose(success, at: 16).happy < 0.01)
clock.tap(at: 16)
precondition(clock.pose(face(.listening), at: 16.1).happy > 0)
precondition(clock.pose(face(.listening), at: 17).happy == 0)

_ = clock.pose(face(.idle), at: 18)
precondition(clock.pose(success, at: 19).happy == 0)
var next = success
next.resultID = 3
precondition(clock.pose(next, at: 20).happy == 1)
precondition(clock.pose(success, at: 21).happy == 0)
precondition(clock.pose(next, at: 22).happy == 0)
var ticks = MuseClock()
let first = ticks.pose(face(.idle), at: 1)
precondition(ticks.pose(.working, at: 1.01).mode == first.mode)
precondition(ticks.pose(.working, at: 1.05).working)

// The floating agent at rest says whether it can start a talk; while the pilot prepares or runs, the phase shows.
precondition(MusePose.followsPhase(talking: false, bubbleOut: true, pilotBusy: true))
precondition(!MusePose.followsPhase(talking: false, bubbleOut: true, pilotBusy: false))
precondition(MusePose.followsPhase(talking: false, bubbleOut: false, pilotBusy: false))
precondition(!MusePose.followsPhase(talking: true, bubbleOut: false, pilotBusy: true))
