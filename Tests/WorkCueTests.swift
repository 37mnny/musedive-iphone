var work = WorkCue()
expectEqual(work.begin(at: 0), .began)
expectEqual(work.overlay(at: 0), .working)
work.end(at: 1, ok: false)
// A pause shorter than quietSeconds between two commands keeps one job.
expectEqual(work.check(at: 6.99, commandsAtWork: 0, phase: .idle), nil)
expectEqual(work.begin(at: 6.99), nil)
work.end(at: 8, ok: false)
expectEqual(work.check(at: 40, commandsAtWork: 1, phase: .idle), nil)
work.end(at: 41, ok: true)
expectEqual(work.check(at: 46.99, commandsAtWork: 0, phase: .idle), nil)
expectEqual(work.check(at: 47, commandsAtWork: 0, phase: .idle), .finished(ok: true))
expectEqual(work.overlay(at: 49.99), .result(ok: true))
expectEqual(work.overlay(at: 50), nil)
expectEqual(work.check(at: 51, commandsAtWork: 0, phase: .idle), nil)

// While the turn waits for Muse, or Muse speaks between its commands, more commands may follow.
for phase in [TalkPhase.sending, .thinking, .answering] {
    work = WorkCue()
    expectEqual(work.begin(at: 50), .began)
    expectEqual(work.overlay(at: 50), .working)
    work.end(at: 51, ok: true)
    expectEqual(work.begin(at: 52), nil)
    work.end(at: 53, ok: false)
    expectEqual(work.check(at: 82.99, commandsAtWork: 0, phase: phase), nil)
    expectEqual(work.check(at: 83, commandsAtWork: 0, phase: phase), .finished(ok: false))
    expectEqual(work.overlay(at: 83), .result(ok: false))
}

expectEqual(work.begin(at: 84), .began)
expectEqual(work.overlay(at: 84), .working)
work.end(at: 85, ok: true)
expectEqual(work.check(at: 95, commandsAtWork: 0, phase: .answering), nil)
expectEqual(work.check(at: 95, commandsAtWork: 0, phase: .idle), .finished(ok: true))

let phases: [TalkPhase] = [.idle, .preparing, .listening, .sending, .thinking, .answering]
for from in phases {
    for to in phases {
        expectEqual(WorkCue.heard(from: from, to: to), from == .sending && to == .thinking)
    }
}

// A turn records from .preparing on (the start tone's lead), so no cue sound may land in it.
for phase in phases {
    expectEqual(WorkCue.maySound(during: phase), phase != .preparing && phase != .listening)
}

// Listening and preparing keep their own face; otherwise the job shows on the floating agent.
let listening = AgentFace.at(1, phase: .listening, ready: true, speaking: false, level: 0.5)
expectEqual(WorkCue.face(listening, overlay: .working, phase: .listening), listening)
expectEqual(WorkCue.face(listening, overlay: .result(ok: true), phase: .listening), listening)
let preparing = AgentFace.at(1, phase: .preparing, ready: true, speaking: false, level: 0)
expectEqual(WorkCue.face(preparing, overlay: .working, phase: .preparing), preparing)
let resting = AgentFace.at(1, phase: .idle, ready: true, speaking: false, level: 0)
expectEqual(WorkCue.face(resting, overlay: .working, phase: .idle), .working)
expectEqual(WorkCue.face(resting, overlay: .result(ok: false), phase: .idle).caption, AgentFace.resultCaption(ok: false))
expectEqual(WorkCue.face(resting, overlay: .result(ok: false), phase: .idle).mood, resting.mood)
expectEqual(WorkCue.face(resting, overlay: nil, phase: .idle), resting)
for ok in [false, true] {
    var turn = WorkCue()
    expectEqual(turn.turnEnded(at: 0, commandsAtWork: 0), nil)
    expectEqual(turn.begin(at: 1), .began)
    expectEqual(turn.turnEnded(at: 2, commandsAtWork: 0), nil)
    turn.end(at: 3, ok: ok)
    let done = 3 + WorkCue.quietSeconds
    expectEqual(turn.turnEnded(at: done, commandsAtWork: 1), nil)
    // A turn ends 4 s after Muse's last reply, while Muse may still be choosing its next command.
    expectEqual(turn.turnEnded(at: 5, commandsAtWork: 0), nil)
    expectEqual(turn.turnEnded(at: done, commandsAtWork: 0), .finished(ok: ok))
    expectEqual(turn.overlay(at: done), .result(ok: ok))
    expectEqual(turn.overlay(at: done + WorkCue.resultSeconds), nil)
    expectEqual(turn.turnEnded(at: done + 1, commandsAtWork: 0), nil)
}

for phase in [TalkPhase.answering, .thinking] {
    var job = WorkCue()
    expectEqual(job.begin(at: 0), .began)
    job.end(at: 1, ok: true)
    job.replied(at: 2)
    expectEqual(job.check(at: 4.4, commandsAtWork: 0, phase: phase), nil)
    expectEqual(job.check(at: 4.5, commandsAtWork: 1, phase: phase), nil)
    expectEqual(job.check(at: 4.5, commandsAtWork: 0, phase: phase), .finished(ok: true))
    expectEqual(job.begin(at: 5), .began)
    job.end(at: 6, ok: false)
    expectEqual(job.turnEnded(at: 7, commandsAtWork: 0), nil)
}

var lateAnswer = WorkCue()
expectEqual(lateAnswer.begin(at: 0), .began)
lateAnswer.end(at: 1, ok: true)
lateAnswer.replied(at: 30)
expectEqual(lateAnswer.check(at: 31, commandsAtWork: 0, phase: .answering), nil)
expectEqual(lateAnswer.check(at: 32.5, commandsAtWork: 0, phase: .answering), .finished(ok: true))

var sequence = WorkCue()
expectEqual(sequence.begin(at: 0), .began)
sequence.replied(at: 1)
sequence.end(at: 2, ok: true)
expectEqual(sequence.check(at: 5, commandsAtWork: 0, phase: .answering), nil)
expectEqual(sequence.turnEnded(at: 5, commandsAtWork: 0), nil)
sequence.replied(at: 6)
expectEqual(sequence.begin(at: 7), nil)
expectEqual(sequence.check(at: 9, commandsAtWork: 1, phase: .thinking), nil)
sequence.end(at: 10, ok: false)
expectEqual(sequence.check(at: 11, commandsAtWork: 0, phase: .answering), nil)
sequence.replied(at: 12)
expectEqual(sequence.turnEnded(at: 12.1, commandsAtWork: 0), .finished(ok: false))
// A call that is not a phone job (camera.capture) after a reply: the reply was not Muse's answer yet.
var look = WorkCue()
expectEqual(look.begin(at: 0), .began)
look.end(at: 1, ok: true)
look.replied(at: 2)
look.invoked()
expectEqual(look.check(at: 4.5, commandsAtWork: 0, phase: .answering), nil)
expectEqual(look.turnEnded(at: 5, commandsAtWork: 0), nil)
look.replied(at: 6)
expectEqual(look.check(at: 8.5, commandsAtWork: 0, phase: .answering), .finished(ok: true))

// MARK: What Muse said after its last job is the finish's message

var told = WorkCue()
expectEqual(told.begin(at: 0), .began)
told.replied(at: 0.5, text: "ダウンロードしますね")
told.end(at: 1, ok: true)
told.replied(at: 2, text: "パスワードの入力が必要で止まりました")
told.replied(at: 2.2, text: "パスワードを入れてください")
expectEqual(told.finishReply, nil, "nothing is the message before the job is over")
expectEqual(told.check(at: 4.7, commandsAtWork: 0, phase: .answering), .finished(ok: true))
expectEqual(told.finishReply, "パスワードの入力が必要で止まりました\nパスワードを入れてください",
            "the replies after the last job, not the one announcing it")
expectEqual(told.overlay(at: 4.7 + WorkCue.resultSeconds), .result(ok: true), "a message stays up longer than the mark")
expectEqual(told.overlay(at: 4.7 + WorkCue.replySeconds), nil)
expectEqual(told.begin(at: 20), .began)
expectEqual(told.finishReply, nil, "the next job starts without the old message")

var quietJob = WorkCue()
expectEqual(quietJob.begin(at: 0), .began)
quietJob.replied(at: 0.5, text: "開きます")
quietJob.end(at: 1, ok: true)
expectEqual(quietJob.check(at: 7, commandsAtWork: 0, phase: .idle), .finished(ok: true))
expectEqual(quietJob.finishReply, nil, "Muse said nothing after the job: the plain result")

var lookedAgain = WorkCue()
expectEqual(lookedAgain.begin(at: 0), .began)
lookedAgain.end(at: 1, ok: true)
lookedAgain.replied(at: 2, text: "画面を見てみます")
lookedAgain.invoked()
lookedAgain.replied(at: 6, text: "見つかりませんでした")
expectEqual(lookedAgain.check(at: 8.5, commandsAtWork: 0, phase: .answering), .finished(ok: true))
expectEqual(lookedAgain.finishReply, "見つかりませんでした", "a reply before another call was not the answer")
finish("WorkCueTests")
