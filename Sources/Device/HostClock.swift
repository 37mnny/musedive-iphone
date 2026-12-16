import CoreMedia
import Foundation

/// The clock screen frames are stamped with.
@MainActor
final class HostClock: PilotClock {
    nonisolated static var seconds: Double { CMClockGetTime(CMClockGetHostTimeClock()).seconds }
    var now: Double { Self.seconds }
    func sleep(_ seconds: Double) async { try? await Task.sleep(for: .milliseconds(Int(seconds * 1000))) }
}
