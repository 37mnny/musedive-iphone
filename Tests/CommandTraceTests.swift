import Foundation

// MARK: Our own error text keeps its first words; anything after them stays out

expectEqual(CommandTrace.failure(command: "phone.tap", result: ["ok": false, "error": "another phone action is already running"]),
            "cmd phone.tap failed why=another_phone_action_is_already")
expectEqual(CommandTrace.failure(command: "phone.type", result: ["ok": false, "error": "iPhone not ready: open Adv Pilot and tap 準備して待機する (hid=true)"]),
            "cmd phone.type failed why=iphone_not_ready", "stops at the colon: nothing of the state after it")
expectEqual(CommandTrace.failure(command: "phone.tap", result: ["ok": false, "error": "tap failed: メモ (12, 40)"]),
            "cmd phone.tap failed why=tap_failed", "the target's name and position stay out")
expectEqual(CommandTrace.failure(command: "phone.open", result: ["ok": false, "error": "LINE を開けませんでした"]),
            "cmd phone.open failed why=line", "a Japanese word ends the reason")
expectEqual(CommandTrace.failure(command: "phone.key", result: ["ok": false]), "cmd phone.key failed why=none")
expectEqual(CommandTrace.failure(command: "phone.key", result: ["ok": false, "error": "（理由）"]), "cmd phone.key failed why=other")

let plan = RunReport(outcome: .notVerified, reason: .appNotOpened, failedStep: 0, steps: [.init(index: 0, reason: .appNotOpened, seconds: 9)])
expectEqual(CommandTrace.failure(command: "phone.run", result: ["ok": false, "error": plan.failureText(of: 1) as Any]),
            "cmd phone.run failed why=plan_not_verified", "a plan's outcome stays in the line")

// MARK: The command's name is Muse's: only its plain shape is kept

expectEqual(CommandTrace.failure(command: "Phone.Tap\nsecret", result: ["ok": false]), "cmd phone.tapsecret failed why=none")
expectEqual(CommandTrace.failure(command: "メモ", result: ["ok": false]), "cmd other failed why=none")
expect(CommandTrace.failure(command: String(repeating: "a", count: 100), result: ["ok": false]).count < 80,
       "a long name is cut")

// MARK: Refused before it ran

expectEqual(CommandTrace.refused(command: "phone.type", why: "hid"), "cmd phone.type refused why=hid")

finish("CommandTraceTests")
