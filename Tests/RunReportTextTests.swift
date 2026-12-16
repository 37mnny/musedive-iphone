import Foundation

let verified = RunReport(outcome: .verified, reason: .ok, failedStep: nil, steps: [.init(index: 0, reason: .ok, seconds: 3.04)])
expectEqual(verified.failureText(of: 1), nil)
expectEqual(verified.traceLine(of: 1), "plan outcome=verified reason=ok step=- steps=1 done=1 secs=3.0")

let stopped = RunReport(outcome: .notVerified, reason: .appNotOpened, failedStep: 1, steps: [
    .init(index: 0, reason: .ok, seconds: 2.46), .init(index: 1, reason: .appNotOpened, seconds: 11.04)
])
expectEqual(stopped.failureText(of: 3),
            "plan not verified (appNotOpened) at step 2 of 3. The screen may have changed anyway: look with phone.screen before retrying.")
expectEqual(stopped.traceLine(of: 3), "plan outcome=not_verified reason=appNotOpened step=1 steps=3 done=2 secs=2.5,11.0")

let unchecked = RunReport(outcome: .notVerified, reason: .nothingChecked, failedStep: nil, steps: [.init(index: 0, reason: .ok, seconds: 1)])
expectEqual(unchecked.failureText(of: 1),
            "plan not verified (nothingChecked): every step ran (1 in all), but the last action was not checked with SEE. Look with phone.screen before running any of them again.")

// A stopped run says what stopped it, when the app knows.
let dropped = RunReport(outcome: .notVerified, reason: .cancelled, failedStep: 0, steps: [.init(index: 0, reason: .cancelled, seconds: 6.7)])
expectEqual(dropped.failureText(of: 5, stoppedBy: .inputLost),
            "plan not verified (cancelled: bluetooth input lost) at step 1 of 5. The ESP32 board's Bluetooth input to the iPhone dropped. "
            + "Other commands are refused until it is back: wait until device.health shows hid_connected true, "
            + "then check the screen with phone.screen before going on.")
expectEqual(dropped.failureText(of: 5, stoppedBy: .appOpened),
            "plan not verified (cancelled: app opened) at step 1 of 5. Someone opened MuseDive on the iPhone during the run. "
            + "Do not run it again unless asked.")
expectEqual(dropped.failureText(of: 5),
            "plan not verified (cancelled) at step 1 of 5. The screen may have changed anyway: look with phone.screen before retrying.")
expectEqual(stopped.failureText(of: 3, stoppedBy: .inputLost), stopped.failureText(of: 3), "only a cancelled run has a cause")

// phone.open with an English name: Apple's apps may carry a translated name under their icon.
expectEqual(PhoneCommand.openFailure(name: "Notes", reason: .appNotFound),
            "could not open Notes: appNotFound. Use the name shown under the app's icon on this iPhone; Apple's own apps may carry a translated name (メモ for Notes, 設定 for Settings).")
expectEqual(PhoneCommand.openFailure(name: "メモ", reason: .appNotFound), "could not open メモ: appNotFound")
expectEqual(PhoneCommand.openFailure(name: "Notes", reason: .homeNotReached), "could not open Notes: homeNotReached")

let blocked = RunReport(outcome: .blocked, reason: .policy, failedStep: nil, steps: [])
expectEqual(blocked.failureText(of: 2), "plan blocked (policy). Nothing was done.")
expectEqual(blocked.traceLine(of: 2), "plan outcome=blocked reason=policy step=- steps=2 done=0 secs=-")

let lost = RunReport(outcome: .blocked, reason: .captureLost, failedStep: nil, steps: [])
expectEqual(lost.failureText(of: 1), "plan blocked (captureLost). Nothing was done.")
finish("RunReportTextTests")
