import Foundation

func state(_ lastPoll: Double?, _ now: Double) -> KeyboardSwitchBack.State {
    KeyboardSwitchBack.state(lastPoll: lastPoll, since: 10, now: now)
}

expectEqual(state(10, 10.1), .waiting, "the extension's own switch starts 0.14 s after the ack")
expectEqual(state(10, 10.29), .waiting)
expectEqual(state(10, 10.31), .gone, "no poll since the ack: it left with the switch")
expectEqual(state(10.2, 10.4), .waiting, "polled 0.2 s ago: maybe still there")
expectEqual(state(10.2, 10.46), .gone)
expectEqual(state(nil, 10.31), .gone)
// Still on screen: it polls every 0.1 s.
expectEqual(state(10.5, 10.55), .waiting)
expectEqual(state(10.55, 10.61), .stuck)
expectEqual(state(10.65, 10.7), .stuck)
// A late switch that stops the polls before the limit still counts.
expectEqual(state(10.3, 10.58), .gone)
expectEqual(state(10.4, 10.62), .stuck, "0.2 s without a poll is not yet proof at the limit")

// Checked again right before the tap on 🌐: a switch that came during the pointer's move must not be followed by it.
expectEqual(KeyboardSwitchBack.shown(lastPoll: 10, now: 10.2), true)
expectEqual(KeyboardSwitchBack.shown(lastPoll: 10, now: 10.26), false)
expectEqual(KeyboardSwitchBack.shown(lastPoll: nil, now: 10), false)
finish("KeyboardSwitchBackTests")
