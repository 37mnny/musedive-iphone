#if !LAB_PAD
import UIKit

extension AgentBubble {
    /// a: active, i: inactive (a system sheet over the app), b: background. For the debug trace only.
    static var appState: String {
        switch UIApplication.shared.applicationState {
        case .active: "a"
        case .inactive: "i"
        default: "b"
        }
    }

    /// True once the app has been active, and `ready`, for AgentStart.steadySeconds; false if `going` turns false
    /// or that does not happen within AgentStart.longestWait.
    static func untilSteadyActive(while going: () -> Bool, ready: () -> Bool) async -> Bool {
        var steady = AgentStart.Steady()
        let clock = ContinuousClock()
        let start = clock.now
        while going() {
            let elapsed = start.duration(to: clock.now)
            let seconds = Double(elapsed.components.seconds) + Double(elapsed.components.attoseconds) / 1e18
            if steady.observe(active: UIApplication.shared.applicationState == .active && ready(), at: seconds) { return true }
            guard seconds < AgentStart.longestWait else { return false }
            try? await Task.sleep(for: .milliseconds(100))
        }
        return false
    }
}
#endif
