#if !LAB_PAD
import Foundation
import AppIntents
import Combine

@MainActor
final class ShowAgentRequests: ObservableObject {
    static let shared = ShowAgentRequests()
    @Published var pending = false
}

/// A plain intent, not an AudioRecordingIntent: with the agent up the audio session stays active, and iOS ends the
/// app when an AudioRecordingIntent finishes that way without a Live Activity. The floating agent already holds the
/// microphone open, so a press from the background needs no recording permission of its own.
struct ShowAgentIntent: AppIntent {
    static let title: LocalizedStringResource = "Show Muse's avatar"
    static let description = IntentDescription("Shows Muse's face in a small window. While it is up, this does what the window's ⏸ does.")
    static let supportedModes: IntentModes = [.background, .foreground(.dynamic)]

    @MainActor
    func perform() async throws -> some IntentResult {
        UserDefaults.standard.set(true, forKey: SetupProgress.Key.roundButtonUsed)
        if PilotSession.current?.bubble.pressIfFloating() == true { return .result() }
        try await continueInForeground(alwaysConfirm: false)
        ShowAgentRequests.shared.pending = true
        return .result()
    }
}
#endif
