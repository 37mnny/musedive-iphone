/// When the floating agent's picture-in-picture window may start. iOS starts one only from an active scene, and
/// after a manual share the system sheet stays over the app (inactive) until the owner closes it.
enum AgentStart {
    // 0.8 s = the same steady wait the preparation uses before clicking in the app (PilotSession.bringUp).
    static let steadySeconds = 0.8
    // Long enough for the owner to read the sheet and tap outside it.
    static let longestWait = 60.0

    struct Steady {
        private var since: Double?

        /// True once the app has stayed active for `steadySeconds`; any inactive moment starts the count again.
        mutating func observe(active: Bool, at time: Double) -> Bool {
            guard active else { since = nil; return false }
            let start = since ?? time
            since = start
            return time - start >= AgentStart.steadySeconds
        }
    }

    enum Recovery: Equatable { case retryWhenActive, giveUp }

    static func afterRefusal(triedAgain: Bool) -> Recovery {
        triedAgain ? .giveUp : .retryWhenActive
    }
}
