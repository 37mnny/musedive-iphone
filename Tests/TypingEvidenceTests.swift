import Foundation

let input = "日本語入力テスト4🍊"
func checkInsertion(_ text: String, _ before: String?, _ after: String?, hasText: Bool = true,
                    confirmed: Bool = false) {
    let result = TypingEvidence.inserted(text, before: before, hasText: hasText, after: after)
    assert(result != false)
    assert(result == (confirmed ? true : nil))
}
checkInsertion(input, "", input, confirmed: true)
checkInsertion(input, "前", "前" + input, confirmed: true)
checkInsertion(input, nil, input, hasText: false, confirmed: true)
checkInsertion(input, nil, input)
checkInsertion(input, input, input)
checkInsertion(input, "前" + input, input)
checkInsertion(input, "", nil)
checkInsertion(input, "", "")
checkInsertion(input, "前", "別" + input)
checkInsertion(input, "前", "前")
checkInsertion(input, "", "スト4🍊", confirmed: true)
checkInsertion(input, "", "ト4🍊")
checkInsertion("一段落目\n次の段落です", "前", "次の段落です", confirmed: true)
checkInsertion("最初。次の文です", "前", "次の文です", confirmed: true)
checkInsertion("🍊", nil, "🍊", hasText: false, confirmed: true)
checkInsertion(String(repeating: "長", count: 300) + input, "前", input, confirmed: true)

func box(_ text: String, _ y: Double = 0.2, _ x: Double = 0.1) -> TextBox {
    TextBox(text, CGRect(x: x, y: y, width: 0.2, height: 0.02))
}
func visible(_ text: String, _ after: [TextBox], before: [TextBox] = [], stamp: Double = 2,
             a: ProbeLogic.Grid? = nil, b: ProbeLogic.Grid? = nil) -> Bool {
    TypingEvidence.visible(text, before: before, after: after, beforeAt: 1, afterAt: stamp, from: a, to: b)
}
let ocr = box("日本語入力テスト４")
assert(visible(input, [ocr]))
assert(visible("日本語 入力\nテスト4🍊", [box("テスト４", 0.24), box("入力", 0.2, 0.5), box("日本語")]))
assert(visible(input, [box("日本語入力"), box("テスト 4", 0.24)]))
assert(!visible(input, [ocr], before: [ocr]))
assert(visible(input, [ocr, box(input, 0.25)], before: [ocr]))
assert(!visible(input, [ocr], stamp: 1))
assert(!visible("🍊", [box("🍊")]))
assert(!visible("OK👍", [box("OK")]))
assert(!visible("abcd🍊🍊🍊", [box("abcd")]))
assert(!visible(input, [box(input, 0.01), box(input, 0.95)]))
let legacy = try JSONDecoder().decode(KeyboardTypeAck.self, from: Data(#"{"id":"a","ok":true,"insertedLength":10,"at":2}"#.utf8))
assert(legacy.inserted == nil && !legacy.confirmed(length: 10))
let ack = KeyboardTypeAck(id: "a", ok: true, insertedLength: input.count, inserted: true)
assert(ack.confirmed(length: input.count) && !ack.confirmed(length: 1))
assert(!KeyboardTypeAck(id: "a", ok: false, insertedLength: input.count, inserted: true).confirmed(length: input.count))
let state = KeyboardBridgeState()
let request = KeyboardTypeRequest(id: "a", text: input, now: 0)
state.enqueue(request)
assert(state.withdrawUnclaimed(id: "a"))
assert(state.claimNext(now: 1) == nil)
state.enqueue(request)
assert(state.claimNext(now: 10) != nil)
assert(!state.withdrawUnclaimed(id: "a"))
assert(state.claimNext(now: 20) == nil)
assert(state.isClaimed(id: "a"))
assert(state.acknowledge(ack, now: 21))
assert(!state.withdrawUnclaimed(id: "a"))
assert(state.receivedAck(id: "a") == ack)
state.clear()
assert(!state.withdrawUnclaimed(id: "a"))

let grid = ProbeLogic.Grid(width: 20, height: 20, gray: Array(repeating: 120, count: 400))
var pixels = grid.gray
pixels[4 * grid.width + 5] = 0
let edited = ProbeLogic.Grid(width: grid.width, height: grid.height, gray: pixels)
assert(visible(input, [ocr], a: grid, b: edited))
assert(!visible(input, [box(input, 0.4)], a: grid, b: edited))
assert(!visible(input, [ocr], a: grid, b: grid))
let unknown = try JSONDecoder().decode(KeyboardTypeAck.self, from: Data(#"{"id":"x","ok":false,"inserted":null,"insertedLength":0,"at":1}"#.utf8))
assert(!unknown.confirmed(length: 1))
let skipped = KeyboardTypeAck(id: "x", ok: false, insertedLength: 0, inserted: false)
let decoded = try JSONDecoder().decode(KeyboardTypeAck.self, from: JSONEncoder().encode(skipped))
assert(decoded.inserted == false && !decoded.confirmed(length: 1))

assert(TypingEvidence.canFallback(withdrawn: true, ack: nil))
assert(TypingEvidence.canFallback(withdrawn: false, ack: skipped))
assert(!TypingEvidence.canFallback(withdrawn: false, ack: nil))
assert(!TypingEvidence.canFallback(withdrawn: false, ack: unknown))
assert(!TypingEvidence.canFallback(withdrawn: false, ack: legacy))
assert(!TypingEvidence.canFallback(withdrawn: false, ack: ack))
assert(!visible("™™", [box("TMTM")]))

// Hosts that cut the context at a line or sentence show only the last part.
checkInsertion("ありがとう。またね", "前", "またね", confirmed: true)
checkInsertion("お疲れ様です。\n田中", "", "田中", confirmed: true)
checkInsertion("お疲れ様です。\n田中", nil, "田中", hasText: false)
checkInsertion("ありがとう。またね", "前", "ね")
checkInsertion("ありがとう。またね", "またね", "またね")
checkInsertion("了解です\n", "前", "")
// OCR boxes are case-folded, so the typed text must be too.
assert(visible("LINEで送ります", [box("LINEで送ります")]))
assert(visible("ＯＫです、了解しました", [box("OKです、了解しました")]))
// Chat fields sit just above the software keyboard, or near the bottom with a hardware keyboard.
assert(visible(input, [box("日本語入力テスト４", 0.57)]))
assert(visible(input, [box("日本語入力テスト４", 0.88)]))
assert(!visible(input, [box("日本語入力テスト４", 0.97)]))

let misread = box("前日本語入カテスト４後")
assert(!visible(input, [box("日本話入カテスト４")], a: grid, b: edited))
assert(!visible(input, [misread, misread], before: [misread], a: grid, b: edited))
assert(!visible("日本語入力テス", [box("日本語入カテス")], a: grid, b: edited))
assert(!visible(input, [misread], a: grid, b: grid))
assert(visible(input, [misread], a: grid, b: edited))

let check = TypingEvidence.pasteCheck(input, before: [], after: [misread],
                                      beforeAt: 1, afterAt: 2, from: grid, to: edited)
assert(check.confirmed && check.rows == 1 && check.beforeCount == 0 && check.afterCount == 0)
assert(check.distance == 1 && check.needleLength == 9 && check.tolerance == 1)
let exact = TypingEvidence.pasteCheck(input, before: [ocr], after: [ocr, ocr],
                                      beforeAt: 1, afterAt: 2, from: nil, to: nil)
assert(exact.confirmed && exact.rows == -1 && exact.beforeCount == 1 && exact.afterCount == 2 && exact.distance == 0)
assert(visible(input, [box("前日本語入テスト４後")]))
assert(visible(input, [box("前日本語入文力テスト４後")]))
assert(!visible(input, [misread], before: [ocr]))
assert(visible(input, [ocr], before: [misread]))
let longNeedle = String(repeating: "あ", count: 16)
assert(visible(longNeedle, [box(String(repeating: "あ", count: 14))]))
// A field's length limit cuts the end off a paste; a misread may fall anywhere but the last two characters.
let thanks = "ありがとうございました、また明日"
assert(visible(thanks, [box("ありかとうこざいました、また明日")]))
assert(!visible(thanks, [box("ありがとうございました、また明"), box("送信", 0.3)]))
assert(!visible("user.name+newsletter@example.jp", [box("user.name+newsletter@example"), box("Password", 0.3)]))
assert(!visible("来週の打ち合わせは水曜日です", [box("来週の打ち合わせは水曜日で"), box("送信", 0.3)]))
assert(!visible(input, [box("前日本語入力テスト９後")]))
let largeFrame = box(String(repeating: "外", count: 32_000))
assert(!visible(longNeedle, [box(String(repeating: "あ", count: 14))], before: [largeFrame]))
assert(visible(longNeedle, [box(longNeedle)], before: [largeFrame]))
// Copies already on screen before a paste: the whole content band, lines joined as the paste check reads them.
let pasted = "貼り付け確認テスト🍊"
assert(TypingEvidence.copies(pasted, in: []) == 0)
assert(TypingEvidence.copies(pasted, in: [box("貼り付け確認テスト🍊")]) == 1)
assert(TypingEvidence.copies(pasted, in: [box("貼り付け確認"), box("テスト🍊", 0.2, 0.5)]) == 1)
assert(TypingEvidence.copies(pasted, in: [box("貼り付け確認テスト"), box("貼り付け確認テスト", 0.6)]) == 2)
assert(TypingEvidence.copies(pasted, in: [box("貼り付け確認テスト", 0.97)]) == 0)
assert(TypingEvidence.copies(pasted, in: [box("貼り付け確テスト")]) == 0)
assert(TypingEvidence.copies("🍊", in: [box("🍊")]) == 0)
// A diagnostic count only: short text is also found inside longer words.
assert(TypingEvidence.copies("OK👍", in: [box("Look")]) == 1)
