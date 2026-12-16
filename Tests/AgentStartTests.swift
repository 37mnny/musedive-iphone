import Foundation

// The share sheet stays over the app after sharing starts: the window may start only once the app has been active
// for a steady moment, not at the first active instant.
var steady = AgentStart.Steady()
expect(!steady.observe(active: false, at: 0))
expect(!steady.observe(active: true, at: 1))
expect(!steady.observe(active: true, at: 1.79))
expect(steady.observe(active: true, at: 1.8))
expect(!steady.observe(active: false, at: 2), "going inactive starts the count again")
expect(!steady.observe(active: true, at: 2.5))
expect(!steady.observe(active: true, at: 3.25))
expect(steady.observe(active: true, at: 3.5))

// A start that iOS refuses (often: the scene was not active yet) is tried once more when the app is active again;
// a second refusal gives up.
expectEqual(AgentStart.afterRefusal(triedAgain: false), .retryWhenActive)
expectEqual(AgentStart.afterRefusal(triedAgain: true), .giveUp)
finish("AgentStartTests")
