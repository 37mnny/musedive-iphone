#if !LAB_PAD
import Foundation

extension TalkController {
    func finishActivity(signal: WorkSignal, failure: String?, stopped: Bool) {
        if TalkAudio.holdOpen {
            if let failure { activity.report(String(localized: "Could not do it"), failure) }
            activity.show(.idle)
            return
        }
        TalkAudio.release()
        // A failed or stopped turn says so first; the work result then comes by notification or tone.
        if failure == nil, !stopped, signal.endTurn() || (!signal.working && activity.endWithRecentResult()) { return }
        if let failure { activity.report(String(localized: "Could not do it"), failure) }
        activity.end(failure != nil ? String(localized: "Could not do it") : stopped ? String(localized: "Conversation stopped")
                     : reply.isEmpty ? String(localized: "Ended") : String(localized: "Answered"),
                     line: failure ?? "")
    }
}
#endif
