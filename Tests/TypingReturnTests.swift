import Foundation

func line(_ text: String, _ x: CGFloat, _ y: CGFloat, w: CGFloat = 0.1) -> TextBox {
    TextBox(text, CGRect(x: x - w / 2, y: y - 0.011, width: w, height: 0.022))
}

func grid(_ cells: Int = 0, bar: Bool = false) -> ProbeLogic.Grid {
    var gray = [UInt8](repeating: 120, count: 96 * 207)
    for i in 0..<cells { gray[96 * 30 + i] = 0 }
    if bar { for i in (96 * 116)..<(96 * 124) { gray[i] = 0 } }
    return ProbeLogic.Grid(width: 96, height: 207, gray: gray)
}

let blank = grid()
let clockLine = line("12:01", 0.15, 0.03)
let kana = [
    line("あ", 0.30, 0.635), line("か", 0.50, 0.635), line("さ", 0.70, 0.635),
    line("た", 0.30, 0.70), line("な", 0.50, 0.70), line("は", 0.70, 0.70), line("空白", 0.90, 0.70),
    line("ABC", 0.10, 0.765), line("ま", 0.30, 0.765), line("や", 0.50, 0.765), line("ら", 0.70, 0.765),
    line("改行", 0.90, 0.80), line("☆123", 0.10, 0.83), line("わ", 0.50, 0.83), line("、。?!", 0.70, 0.83),
]
let predictions = [line("私", 0.2, 0.575), line("今日", 0.5, 0.575)]
let clipboard = [line("テスト", 0.3, 0.57, w: 0.3), line("Adv Pilotからペースト", 0.3, 0.585, w: 0.3)]
let title = line("買い物リスト", 0.3, 0.15, w: 0.4)
// The floating window's caption, in the language the window shows (English here: the tests run without the catalog).
let caption = line(AgentFace.working.caption, 0.8, 0.12)
let start = [clockLine] + kana + predictions
let end = [clockLine] + kana + clipboard
let caret = grid(10, bar: true)

func check(_ original: [TextBox], _ current: [TextBox], before: ProbeLogic.Grid? = blank,
           after: ProbeLogic.Grid? = blank, background: Bool = true) -> TypingReturn.Verdict {
    TypingReturn.check(original, current, before: before, after: after, inBackground: background)
}

let field = check(start, end, after: caret)
let early = check(start, end, after: caret, background: false)
expectEqual(field.reason, .keyboard)
expect(field.returned && !early.returned, "background required")
expectEqual(early.reason, .state)
for result in [field, early] {
    expectEqual(result.band, 10.0 / 9600)
    expectEqual([result.anchorsFound, result.anchors, result.keysFound, result.keys], [0, 0, 15, 15])
}
let extra = line("^_^", 0.30, 0.83)
expectEqual(check(start + [extra], end + [extra]).keysFound, 16)
let note = [title] + kana
let text = check(note, note, after: grid(10))
expectEqual(text.reason, .text)
expect(text.returned && text.anchors == 1 && text.anchorsFound == 1, "title in place")
expectEqual(check(note, note, after: grid(288)).reason, .text)
expectEqual(check(note, note, after: grid(480)).reason, .band)
expectEqual(check(note, kana).reason, .textLost)
expectEqual(check(start, end, after: grid(191)).reason, .keyboard)
expectEqual(check(start, end, after: grid(192)).reason, .blankBand)
expectEqual(check(start, end, after: grid(193)).reason, .blankBand)
let dark = ProbeLogic.Grid(width: 96, height: 207, gray: Array(repeating: 0, count: 96 * 207))
expectEqual(check(start, end, after: dark).reason, .blankBand)
expectEqual(check(start, end + [line("新着メッセージ", 0.5, 0.10, w: 0.4)]).reason, .newText)
expectEqual(check(start + [line("+", 0.9, 0.1)], end + [line("<", 0.1, 0.1)]).reason, .keyboard)
expectEqual(check([clockLine], [clockLine]).reason, .fewKeys)
expectEqual(check(start, clipboard + kana.prefix(4)).reason, .fewKeys)
expectEqual(check(start, [clockLine]).reason, .fewKeys)

func replacing(_ old: String, with new: String) -> [TextBox] {
    end.map { $0.text == old ? TextBox(new, $0.rect) : $0 }
}
let sendKeys = replacing("改行", with: "送信")
expectEqual(check(start, sendKeys).reason, .keysChanged)
expectEqual(check(sendKeys, sendKeys).reason, .keyboard)
expectEqual(check(start, replacing("あ", with: "ぁ")).reason, .keyboard)
expectEqual(check(start, replacing("空白", with: "空日")).reason, .keysChanged)
expectEqual(check(start, end.filter { $0.text != "改行" }).reason, .keysChanged)
expectEqual(check(start, end + [line("追加", 0.1, 0.7)]).reason, .keysChanged)
let singles = predictions + kana.filter { $0.text.count == 1 }
expectEqual(check(singles, singles).reason, .noReturnKey)
expectEqual(check(start, kana + [line("送信", 0.8, 0.575)]).reason, .keyboard)

let withoutReturn = kana.filter { $0.text != "改行" }
expectEqual(check(start.filter { $0.text != "改行" }, withoutReturn + clipboard).reason, .keyboard)
let leftOnly = predictions + kana.filter { $0.rect.midX < 0.75 }
expectEqual(check(leftOnly, leftOnly).reason, .noReturnKey)

func moved(_ lines: [TextBox], dx: CGFloat = 0, dy: CGFloat = 0) -> [TextBox] {
    lines.map { TextBox($0.text, $0.rect.offsetBy(dx: dx, dy: dy)) }
}
expectEqual(check(note, moved([title], dy: 0.05) + kana).reason, .textLost)
expectEqual(check(note, moved([title], dx: 0.05) + kana).reason, .textLost)
expectEqual(check(start, moved(kana, dy: 0.04) + clipboard).reason, .fewKeys)
expectEqual(check(start, moved(kana, dx: 0.05) + clipboard).reason, .fewKeys)
expectEqual(check(start, end + [line("新着メッセージ", 0.5, 0.10, w: 0.4)], after: dark).reason, .newText)
expectEqual(check([clockLine] + kana, end).keys, 15)
expectEqual(check(start, [clockLine] + kana).keys, 15)
expectEqual(check(start, end + [line("メールで送る", 0.5, 0.10, w: 0.4)]).reason, .newText)

let home = TextBox("q search", CGRect(x: 0.431, y: 0.827, width: 0.144, height: 0.014))
let spotlight = TextBox("siri suggestions", CGRect(x: 0.036, y: 0.073, width: 0.308, height: 0.021))
expectEqual(check(start, kana + [home]).reason, .home)
expectEqual(check(start, kana + [spotlight]).reason, .search)
let missing = check(start, end, before: nil)
expectEqual(missing.reason, .noGrid)
expectEqual(missing.band, nil)
let small = ProbeLogic.Grid(width: 20, height: 20, gray: Array(repeating: 120, count: 400))
let other = ProbeLogic.Grid(width: 20, height: 20, gray: Array(repeating: 0, count: 400))
expectEqual(check(start, end, before: small).band, 1)
expectEqual(check(start, end, before: small).reason, .blankBand)
expectEqual(check(note, note, before: small).reason, .band)
let floating = check([caption], [caption])
expectEqual(floating.reason, .fewKeys)
expect(!floating.returned && floating.anchors == 0, "floating caption alone")
expectEqual(check([caption] + kana, [caption] + kana).reason, .keyboard)
expectEqual(check(kana, [caption] + kana).reason, .keyboard)
let lost = check(note + [caption], [caption] + kana)
expectEqual(lost.reason, .textLost)
expectEqual(lost.anchors, 1)

let label = TextBox("メモ", CGRect(x: 0.05, y: 0.10, width: 0.15, height: 0.03))
let time = TextBox("12:00", CGRect(x: 0.05, y: 0, width: 0.15, height: 0.03))
expectEqual(check([label], [label], before: small, after: small).reason, .text)
expectEqual(check([label], [label], before: small, after: other).reason, .band)
expectEqual(check([time], [time], before: small, after: small).reason, .fewKeys)
expectEqual(check([label], [], before: small, after: small).reason, .textLost)

func diagnostics(_ last: TypingReturn.Verdict?, failed: Bool = false) -> [String: Any] {
    TypingReturn.diagnostics(strokes: 1, looks: 4, state: "background", inputFailed: failed, last: last)
}
let ok = diagnostics(field)
expectEqual(ok.count, 8)
expectEqual(ok["return_strokes"] as? Int, 1)
expectEqual(ok["return_looks"] as? Int, 4)
expectEqual(ok["return_state"] as? String, "background")
expectEqual(ok["return_check"] as? String, "ok")
expectEqual(ok["return_basis"] as? String, "keyboard")
expectEqual(ok["return_band"] as? String, "0.001")
expectEqual(ok["return_anchors"] as? String, "0/0")
expectEqual(ok["return_keys"] as? String, "15/15")
let none = diagnostics(nil)
for key in ["return_band", "return_anchors", "return_keys"] { expectEqual(none[key] as? String, "-") }
for (values, code) in [(none, "no_frame"), (diagnostics(field, failed: true), "hid"), (diagnostics(early), "state")] {
    expectEqual(values["return_check"] as? String, code)
    expect(values["return_basis"] == nil && values.count == 7, "no basis on failure")
}
let output = ok.values.map { String(describing: $0) }.joined().lowercased()
for word in ["テスト", "adv pilot", "私", "今日", "12:01"] { expect(!output.contains(word), "no screen text") }
finish("TypingReturn")
