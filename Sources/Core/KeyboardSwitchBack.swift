import Foundation

/// Whether the app's keyboard left the screen after it typed. On screen it asks the app for work every 0.1 s, so
/// its polls stopping is the sign that iOS switched to the next keyboard.
enum KeyboardSwitchBack {
    enum State: Equatable, Sendable { case waiting, gone, stuck }

    /// Seconds without a poll that show it left: two polls missed, and more than one slow loopback request.
    static let silence = 0.25
    /// Seconds after `since` before it can have left: the extension asks for the switch 0.14 s after its ack.
    static let earliest = 0.3
    /// Seconds after `since` to give up. iOS calls the keyboard's viewWillDisappear as the switch starts, so the polls
    /// stop about 0.2 s after the ack; 0.6 leaves room for a late start.
    static let limit = 0.6

    /// `since` is when the switch was asked for (the ack, or the tap on 🌐); `lastPoll` the extension's last request.
    static func state(lastPoll: Double?, since: Double, now: Double) -> State {
        if !shown(lastPoll: lastPoll, now: now) && now >= since + earliest { return .gone }
        return now >= since + limit ? .stuck : .waiting
    }

    /// Whether the extension still polls.
    static func shown(lastPoll: Double?, now: Double) -> Bool {
        lastPoll.map { now - $0 < silence } ?? false
    }
}
