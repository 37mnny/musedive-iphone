import Foundation

extension RunReport {
    /// What stopped a cancelled run, when the app knows it.
    enum StopCause: Sendable { case inputLost, appOpened }

    /// The error Muse shows for a run that was not verified; nil for a verified one. `total` is the plan's step count.
    func failureText(of total: Int, stoppedBy cause: StopCause? = nil) -> String? {
        let at = failedStep.map { " at step \($0 + 1) of \(total)" } ?? ""
        // Words, not the raw "not_verified": the trace keeps the leading English words of an error.
        switch (outcome, reason, cause) {
        case (.verified, _, _): return nil
        case (.blocked, _, _): return "plan blocked (\(reason.rawValue)). Nothing was done."
        case (.notVerified, .nothingChecked, _):
            // Every step was done: running the plan again would repeat its typing and sending.
            return "plan not verified (nothingChecked): every step ran (\(total) in all), but the last action was not checked with SEE. "
                + "Look with phone.screen before running any of them again."
        case (.notVerified, .cancelled, .inputLost?):
            return "plan not verified (cancelled: bluetooth input lost)\(at). The ESP32 board's Bluetooth input to the iPhone dropped. "
                + "Other commands are refused until it is back: wait until device.health shows hid_connected true, "
                + "then check the screen with phone.screen before going on."
        case (.notVerified, .cancelled, .appOpened?):
            return "plan not verified (cancelled: app opened)\(at). Someone opened \(AppName.display) on the iPhone during the run. "
                + "Do not run it again unless asked."
        case (.notVerified, _, _):
            return "plan not verified (\(reason.rawValue))\(at). The screen may have changed anyway: look with phone.screen before retrying."
        }
    }

    /// One line for the debug trace: names and numbers only.
    func traceLine(of total: Int) -> String {
        let secs = steps.isEmpty ? "-" : steps.map { String(format: "%.1f", $0.seconds) }.joined(separator: ",")
        return "plan outcome=\(outcome.rawValue) reason=\(reason.rawValue) step=\(failedStep.map(String.init) ?? "-") "
            + "steps=\(total) done=\(steps.count) secs=\(secs)"
    }
}
