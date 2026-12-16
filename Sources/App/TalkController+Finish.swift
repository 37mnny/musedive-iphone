#if !LAB_PAD
extension TalkController {
    func finishActivity(signal: WorkSignal, failure: String?, stopped: Bool) {
        if TalkAudio.holdOpen {
            if let failure { activity.report("できませんでした", failure) }
            activity.show(.idle)
            return
        }
        TalkAudio.release()
        // A failed or stopped turn says so first; the work result then comes by notification or tone.
        if failure == nil, !stopped, signal.endTurn() || (!signal.working && activity.endWithRecentResult()) { return }
        if let failure { activity.report("できませんでした", failure) }
        activity.end(failure != nil ? "できませんでした" : stopped ? "会話をやめました" : reply.isEmpty ? "終了しました" : "答えました",
                     line: failure ?? "")
    }
}
#endif
