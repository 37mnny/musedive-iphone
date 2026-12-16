import Foundation

private let rows = "5.1s open: rows headers tophit@0.11,0.08; names name@0.17,0.21 w0.14 exact lead1"
private let hop: [String: Any] = [
    "stage": "foreground", "open_reason": "appNotFound", "failed_step": 0, "returned_to_app": false,
    "open_outcome": "not_verified", "pasteboard_changed": false,
    "open_trace": ["0.0s home: stroke 120@20 reached=true", rows, "6.0s home: already there"],
    "texts": ["メモの本文"],
]
expectEqual(TypingFailureNote.message("clipboard_hop could not foreground Adv Pilot", hop),
            "clipboard_hop could not foreground Adv Pilot [stage=foreground open_reason=appNotFound failed_step=0 "
                + "returned_to_app=false | \(rows)]",
            "the reason codes and the search rows ride on the message")
expect(!TypingFailureNote.message("x", hop).contains("メモ"), "screen text never")

private var attempt = hop
attempt["return_strokes"] = 1
attempt["return_check"] = "few_keys"
expectEqual(TypingFailureNote.message("x", attempt),
            "x [stage=foreground open_reason=appNotFound failed_step=0 returned_to_app=false "
                + "return_strokes=1 return_check=few_keys | \(rows)]")
attempt["stage"] = "return"
attempt["return_looks"] = 4
attempt["return_state"] = "background"
attempt["return_band"] = "0.001"
attempt["return_anchors"] = "0/0"
attempt["return_keys"] = "4/15"
expectEqual(TypingFailureNote.message("x", attempt),
            "x [stage=return open_reason=appNotFound failed_step=0 returned_to_app=false return_strokes=1 "
                + "return_looks=4 return_state=background return_check=few_keys return_band=0.001 return_anchors=0/0 return_keys=4/15]")
expectEqual(TypingFailureNote.message("x", ["stage": "verify", "returned_to_app": true, "return_basis": "keyboard",
                                            "open_trace": [rows], "return_check": "ok", "allowed_paste": true]),
            "x [stage=verify returned_to_app=true return_basis=keyboard allowed_paste=true]")

private var noStep = hop
noStep["failed_step"] = NSNull()
noStep["open_trace"] = ["0.0s home: stroke 120@20 reached=false"]
expectEqual(TypingFailureNote.message("x", noStep),
            "x [stage=foreground open_reason=appNotFound failed_step=null returned_to_app=false | 0.0s home: stroke 120@20 reached=false]",
            "without a rows line the last line of the trace")

expectEqual(TypingFailureNote.message("x", ["stage": "ack", "cycles": 3, "used_globe_menu": true, "claimed": true,
                                             "acked": false, "inserted": NSNull()]),
            "x [stage=ack cycles=3 used_globe_menu=true claimed=true acked=false inserted=null]", "keyboard_ext")
expectEqual(TypingFailureNote.message("x", [:]), "x", "nothing to add")
expectEqual(TypingFailureNote.message("x", ["texts": ["a"], "length": 3]), "x", "only diagnosis keys")

private var long = hop
long["open_trace"] = ["9.9s open: rows " + String(repeating: "names name@0.17,0.21 w0.14 exact lead0, ", count: 40)]
expect(TypingFailureNote.message("x", long).count <= 1 + TypingFailureNote.maxNote, "the note stays short")
expect(TypingFailureNote.message("x", long).hasSuffix("…]"), "a cut note says so")

expectEqual(TypingFailureNote.message("x", ["stage": "verify", "returned_to_app": true, "allowed_paste": false,
                                            "verify_looks": 5, "verify_rows": 1, "verify_distance": 2,
                                            "verify_needle_len": 9, "verify_tolerance": 1, "verify_counts": "0/0",
                                            "verify_prior": "1/1", "method": "clipboard_hop"]),
            "x [stage=verify returned_to_app=true allowed_paste=false verify_looks=5 verify_rows=1 verify_counts=0/0 "
                + "verify_prior=1/1 verify_distance=2 verify_needle_len=9]",
            "the paste diagnostics, before and after counts included, go on the error")
expectEqual(TypingFailureNote.message("x", ["stage": "verify", "fallback_from": "keyboard_ext"]),
            "x [stage=verify fallback_from=keyboard_ext]", "a fallback says where it came from")
expect(TypingFailureNote.pasteUnconfirmed(copiesBefore: 0) == "Paste unconfirmed. Check the field before retrying.",
       "nothing like it on screen before")
expect(TypingFailureNote.pasteUnconfirmed(copiesBefore: 1).contains("already on screen"),
       "a copy already on screen hides whether this paste added one")
expectEqual(TypingFailureNote.traceLine(params: ["text": "メモ", "method": "clipboard_hop", "clear": true],
                                        result: ["ok": true, "payload": ["method": "clipboard_hop", "committed": true,
                                                                         "return_basis": "keyboard", "return_band": "0.001",
                                                                         "return_keys": "15/15", "allowed_paste": true, "verify_counts": "0/1",
                                                                         "verify_prior": "0/0", "length": 2,
                                                                         "texts": ["メモ"]] as [String: Any]]),
            "phone.type end ok=true asked=clipboard_hop clear=true enter=false method=clipboard_hop committed=true "
                + "return_basis=keyboard return_band=0.001 return_keys=15/15 allowed_paste=true verify_counts=0/1 verify_prior=0/0 length=2",
            "every phone.type leaves a line, success included")
expectEqual(TypingFailureNote.traceLine(params: ["text": "メモ", "method": "メモに書いて"], result: ["ok": false]),
            "phone.type end ok=false asked=other clear=false enter=false", "free text in the method stays out")
expect(TypingFailureNote.traceLine(params: ["method": "romaji"], result: ["ok": true]).contains("asked=romaji"),
       "every method Muse may ask for")
expect(!TypingFailureNote.traceLine(params: ["text": "秘密"], result: ["ok": true, "payload": ["texts": ["秘密"]]])
    .contains("秘密"), "never the text")
finish("TypingFailureNote")
