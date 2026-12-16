#if !LAB_PAD
import AVKit
import SwiftUI
import UIKit

extension AgentBubble: AVPictureInPictureSampleBufferPlaybackDelegate {
    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController, setPlaying playing: Bool) {
        Task { @MainActor in await self.pressed(playing: playing) }
    }

    /// Endless, like a live stream: nothing to seek (iOS 27 still draws a full bar and greyed skip buttons).
    nonisolated func pictureInPictureControllerTimeRangeForPlayback(_ controller: AVPictureInPictureController) -> CMTimeRange {
        CMTimeRange(start: .negativeInfinity, duration: .positiveInfinity)
    }

    /// Always playing: over paused content iOS keeps its controls (the button, skip buttons, bar) on top of the face
    /// for good; over playing content it hides them a moment after a tap. iOS also floats the window by itself, on
    /// leaving the app, only for playing content.
    nonisolated func pictureInPictureControllerIsPlaybackPaused(_ controller: AVPictureInPictureController) -> Bool {
        false
    }

    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController,
                                                didTransitionToRenderSize newRenderSize: CMVideoDimensions) {}

    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController, skipByInterval skipInterval: CMTime,
                                                completion completionHandler: @escaping @Sendable () -> Void) {
        completionHandler()
    }
}

extension AgentBubble: AVPictureInPictureControllerDelegate {
    nonisolated func pictureInPictureControllerDidStartPictureInPicture(_ controller: AVPictureInPictureController) {
        Task { @MainActor in self.didFloat(controller) }
    }

    nonisolated func pictureInPictureControllerDidStopPictureInPicture(_ controller: AVPictureInPictureController) {
        Task { @MainActor in self.didLand() }
    }

    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController,
                                                failedToStartPictureInPictureWithError error: Error) {
        let error = error as NSError
        let reason = error.localizedDescription
        let code = "\(error.domain):\(error.code)"
        Task { @MainActor in
            IntentTrace.note("bubble failed \(code) app=\(AgentBubble.appState)")
            self.failedToFloat(reason)
        }
    }

    nonisolated func pictureInPictureController(_ controller: AVPictureInPictureController,
                                                restoreUserInterfaceForPictureInPictureStopWithCompletionHandler completionHandler: @escaping (Bool) -> Void) {
        Task { @MainActor in self.willRestore() }
        completionHandler(true)
    }
}

#endif
