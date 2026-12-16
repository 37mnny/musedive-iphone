import Foundation

typealias Probe = MuseCallProbe
func bytes(_ value: String) -> Data { Data(value.utf8) }

let id = "12345678-abcd-4321-9876-123456789abc"
expectEqual(Probe.path(callId: id), "/voice/realtime?call_id=\(id)")
let admission = #"""
{"type":"hatch.voice.call.start","call_id":"12345678-abcd-4321-9876-123456789abc","device_id":"node\"\\\n","call_media_type":"audio","proactive_greeting_enabled":false,"screen":false}
{"type":"hatch.voice.capability.offer","end_call_stop":1}
"""#
expectEqual(Probe.admission(callId: id, deviceId: "node\"\\\n"), bytes(admission + "\n"))
let start = Date(timeIntervalSince1970: 1.456)
for (end, expected) in [(2.789, "02.789"), (1.456, "01.457"), (0, "01.457")] {
    let body = Probe.endCallBody(callId: id, startedAt: start, endedAt: Date(timeIntervalSince1970: end))
    expectEqual(body, bytes(#"{"call_id":"\#(id)","call_started_at":"1970-01-01T00:00:01.456Z","call_ended_at":"1970-01-01T00:00:\#(expected)Z"}"#))
}
let boundary = Date(timeIntervalSince1970: 1797382923.0045)
expectEqual(Probe.endCallBody(callId: id, startedAt: boundary, endedAt: boundary),
            bytes(#"{"call_id":"\#(id)","call_started_at":"2026-12-16T01:02:03.005Z","call_ended_at":"2026-12-16T01:02:03.006Z"}"#))
let ack = #"{"ok":true,"result":{"ok":true}}"#
expect(Probe.endCallAcknowledged(bytes(ack)))
expect(Probe.endCallAcknowledged(bytes(#"{"ok":true,"response":\#(ack)}"#)))
for bad in ["", "{}", #"{"ok":true}"#, #"{"ok":false,"result":{"ok":true}}"#,
            #"{"ok":true,"result":{"ok":false}}"#, #"{"ok":1,"result":{"ok":true}}"#,
            #"{"response":{"result":{"ok":true}}}"#, #"{"ok":false,"response":\#(ack)}"#] {
    expect(!Probe.endCallAcknowledged(bytes(bad)))
}
let missing = bytes(#"{"ok":false,"error":{"code":"not_found","message":"Not Found"}}"#)
expectEqual(Probe.errorCode(missing), "not_found")
expectEqual(Probe.errorCode(bytes("garbage")), nil)
expectEqual(Probe.errorCode(bytes(#"{"code":"bad !.9-_/?"}"#)), "bad.9-_")
let long = String(repeating: "z", count: 50)
expectEqual(Probe.errorCode(bytes(#"{"code":"\#(long)"}"#)), String(long.prefix(40)))
expectEqual(Probe.verdict(status: 404, body: missing), .notDeployed(code: "not_found"))
expectEqual(Probe.verdict(status: 403, body: Data()), .refused(status: 403, code: nil))
expectEqual(Probe.verdict(status: 404, body: missing).trace, "status=404 code=not_found")
expectEqual(Probe.errorCode(bytes(#"{"code":"NOT_FOUND"}"#)), "not_found")
expectEqual(Probe.errorCode(bytes(#"{"code":"outer","error":{"code":"INNER"}}"#)), "inner")
expectEqual(Probe.errorCode(bytes(#"{"a":{"code":"first"},"code":"outer"}"#)), "outer")
expectEqual(Probe.errorCode(bytes(#"{"z":{"code":"last"},"a":[{"code":"first"}]}"#)), "first")
expectEqual(Probe.errorCode(bytes(#"{"code":"bad_0123456789ABCDEF_x"}"#)), nil)
let ready = #"{"type":"hatch.voice.session","call_id":"\#(id)"}"#
let failure = #"{"type":"error","error":{"code":"SESSION_DEAD"}}"#
expectEqual(Probe.classify(bytes(ready), callId: id), .session)
expectEqual(Probe.classify(bytes(failure), callId: id), .error("session_dead"))
expectEqual(Probe.classify(bytes(#"{"type":"error"}"#), callId: id), .error(nil))
expectEqual(Probe.classify(bytes(ready), callId: "different"), .other)
for line in ["", "{", "{}", #"{"type":"hatch.voice.session"}"#, #"{"type":"audio"}"#] {
    expectEqual(Probe.classify(bytes(line), callId: id), .other)
}
var reader = Probe.MediaReader(callId: id)
expectEqual(reader.read(bytes("junk\n" + ready.dropLast()), end: false), .other)
expectEqual(reader.read(bytes("}\r\n" + failure + "\n"), end: false), .session)
var oversized = Probe.MediaReader(callId: id)
expectEqual(oversized.read(Data(repeating: 32, count: 32769), end: false), .other)
expectEqual(oversized.read(bytes(ready + "\n" + failure), end: true), .error("session_dead"))
expectEqual(Probe.readySeconds, 35)
expectEqual(Probe.Verdict.reset(7).trace, "code=reset_7")
expectEqual(Probe.Verdict.reset(7).text, "Muse turned the call down (reset_7).")
expectEqual(Probe.Verdict.failed("session_dead").trace, "status=2xx code=session_dead")
expectEqual(Probe.Verdict.unconfirmed.text, "The request went through, but whether the call starts could not be confirmed.")
expectEqual(Catalog.japanese(Probe.Verdict.unconfirmed.text), "受付は通りましたが、通話が始まるかは確かめられませんでした。")
expectEqual(Probe.Verdict.failed("session_dead").text, "The request went through, but the call did not start (session_dead).")
expectEqual(Probe.Verdict.noAnswer.trace, "code=no_answer")
expectEqual(Probe.Verdict.cannotConnect("connection").trace, "code=connection")
// The button it names is the one on the same screen.
expect(Probe.Verdict.needsWaitOnce.text.contains("“Check the connection”"))
expect(Catalog.japanese(Probe.Verdict.needsWaitOnce.text)?.contains("「\(Catalog.japanese("Check the connection") ?? "-")」") == true)
let verdicts: [Probe.Verdict] = [.available(endAcknowledged: true), .available(endAcknowledged: false),
    .reset(7), .failed(id), .failed(nil), .unconfirmed, .noAnswer, .needsWaitOnce, .notPaired, .cannotConnect(id), .notDeployed(code: id),
    .verdict(status: 500, body: bytes(#"{"code":"call_id=\#(id)"}"#))]
for verdict in verdicts {
    expect(!verdict.trace.contains("call_id") && !verdict.trace.contains(id))
    expect(verdict.trace.utf8.allSatisfy { (32...126).contains($0) })
    expect(!verdict.text.contains("Done"))
}
finish("MuseCallProbeTests")
