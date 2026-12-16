import Foundation

// The pilot may read a notice still on screen: it must hold nothing it could take for a system button or for the app
// being in front, in English or in Japanese.
let forbidden = ["Done", "OK", "Cancel", "Open", "Allow", "Settings", "Search", "完了", "キャンセル", "開く", "許可", "設定", "検索",
                 "Adv Pilot", "AgentFlick", "MuseDive"]
let labels = Set(forbidden.map { ScreenText.fold(ScreenText.withoutEdgeSymbols($0)) })
for ok in [false, true] {
    let text = FinishNotice.text(ok: ok)
    expectEqual(text.title, ok ? "All set ✓" : "It stopped ✕")
    expectEqual(text.title, AgentFace.resultCaption(ok: ok))
    expectEqual(text.body, ok ? "Muse has finished" : "Muse's operation stopped")
    expectEqual(Catalog.japanese(text.title), ok ? "できたよ ✓" : "とまったよ ✕")
    expectEqual(Catalog.japanese(text.body), ok ? "Muse の操作がおわりました" : "Muse の操作が止まりました")
    for line in [text.title, text.body, Catalog.japanese(text.title) ?? "", Catalog.japanese(text.body) ?? ""] {
        expect(!line.lowercased().contains("adv pilot") && !line.lowercased().contains("agentflick") && !line.lowercased().contains("musedive"))
        for part in [line] + line.split(separator: " ").map(String.init) {
            expect(!forbidden.contains(part), part)
            expect(!labels.contains(ScreenText.fold(ScreenText.withoutEdgeSymbols(part))), part)
        }
        // Japanese runs words together, so a label inside a longer run still counts.
        for word in forbidden where !word.unicodeScalars.allSatisfy(\.isASCII) { expect(!line.contains(word), "\(line): \(word)") }
    }
}

for activity in [false, true] {
    for permission in [FinishNotice.Permission.allowed, .denied, .undecided] {
        for phase in [TalkPhase.idle, .preparing, .listening, .sending, .thinking, .answering] {
            for speaking in [false, true] {
                for busy in [false, true] {
                    for foreground in [false, true] {
                        let channel = FinishNotice.channel(activity: activity, permission: permission,
                                                           phase: phase, speaking: speaking, screenBusy: busy,
                                                           foreground: foreground)
                        // The owner is already giving the next instruction.
                        if phase == .preparing || phase == .listening { expectEqual(channel, FinishNotice.Channel.none); continue }
                        let sound = !speaking
                        // A banner would land on a screen another job is reading.
                        if busy { expectEqual(channel, sound ? .tone : .none) }
                        else if foreground { expectEqual(channel, .inApp(sound: sound)) }
                        else if activity { expectEqual(channel, .activityAlert(sound: sound)) }
                        else if permission == .allowed { expectEqual(channel, .notification(sound: sound)) }
                        else { expectEqual(channel, sound ? .tone : .none) }
                    }
                }
            }
        }
    }
}
expectEqual(FinishNotice.clearWait(postedAgo: nil, removable: true), 0)
expectEqual(FinishNotice.clearWait(postedAgo: 1, removable: true), 0.6)
expectEqual(FinishNotice.clearWait(postedAgo: 7.9, removable: true), 0.6)
expectEqual(FinishNotice.clearWait(postedAgo: 8, removable: true), 0)
// A Live Activity alert cannot be withdrawn: wait it out.
expectEqual(FinishNotice.clearWait(postedAgo: nil, removable: false), 0)
expectEqual(FinishNotice.clearWait(postedAgo: 1, removable: false), 7)
expectEqual(FinishNotice.clearWait(postedAgo: 7.7, removable: false), 0.6)
expectEqual(FinishNotice.clearWait(postedAgo: 8, removable: false), 0)
// The turn's own end uses the Live Activity alert only over another app: in front, iOS may not show it at all.
for foreground in [false, true] {
    for activity in [false, true] {
        for speaking in [false, true] {
            for busy in [false, true] {
                expectEqual(FinishNotice.alertsAtTurnEnd(foreground: foreground, activity: activity, speaking: speaking,
                                                         screenBusy: busy),
                            !foreground && activity && !speaking && !busy)
            }
        }
    }
}

// The in-app toast: only in front, never on a screen a job reads, and not while the next instruction starts.
for phase in TalkPhase.allCases {
    for foreground in [false, true] {
        for busy in [false, true] {
            expectEqual(FinishNotice.showsToast(foreground: foreground, screenBusy: busy, phase: phase),
                        foreground && !busy && phase != .preparing && phase != .listening)
        }
    }
}

// A job that reads the screen waits until the toast has gone, its slide-away included.
expectEqual(FinishNotice.toastWait(foreground: false, resultUntil: 10, now: 9), 0)
expectEqual(FinishNotice.toastWait(foreground: true, resultUntil: nil, now: 9), 0)
expectEqual(FinishNotice.toastWait(foreground: true, resultUntil: 10, now: 9), 0.6)
expectEqual(FinishNotice.toastWait(foreground: true, resultUntil: 10, now: 10.3), 0.6, "still sliding away")
expectEqual(FinishNotice.toastWait(foreground: true, resultUntil: 10, now: 10.4), 0)

// MARK: Muse's own words, when it said something after the last job

let told = FinishNotice.text(ok: true, reply: "**パスワード**の入力が必要です。\n- 設定を開いてください")
expectEqual(told.title, "Muse")
expectEqual(told.body, "パスワードの入力が必要です。 設定を開いてください", "markdown marks and line breaks go")
expectEqual(FinishNotice.text(ok: true, reply: "# 結果\n`App Store` で  `入手` を押しました").body,
            "結果 App Store で 入手 を押しました")
expectEqual(FinishNotice.text(ok: false, reply: "  \n ").title, AgentFace.resultCaption(ok: false), "nothing said: the plain result")
expectEqual(FinishNotice.text(ok: true, reply: nil).title, AgentFace.resultCaption(ok: true))
let longMessage = FinishNotice.text(ok: true, reply: String(repeating: "あ", count: 300)).body
expectEqual(longMessage.count, FinishNotice.messageLength)
expect(longMessage.hasSuffix("…"), "a long message is cut where the banner can still show it")
finish("FinishNoticeTests")
