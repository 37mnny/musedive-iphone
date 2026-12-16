import Foundation

enum MuseCallProbe {
    static let appId = "hatch-web"
    static let readySeconds = 35.0
    static let headSeconds = 30.0
    static let endCallSeconds = 10.0

    static func path(callId: String) -> String { "/voice/realtime?call_id=\(callId)" }

    private static func quoted(_ value: String) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .withoutEscapingSlashes
        return String(decoding: try! encoder.encode(value), as: UTF8.self)
    }

    static func admission(callId: String, deviceId: String) -> Data {
        let lines = #"""
        {"type":"hatch.voice.call.start","call_id":\#(quoted(callId)),"device_id":\#(quoted(deviceId)),"call_media_type":"audio","proactive_greeting_enabled":false,"screen":false}
        {"type":"hatch.voice.capability.offer","end_call_stop":1}
        """#
        return Data((lines + "\n").utf8)
    }

    static func endCallBody(callId: String, startedAt: Date, endedAt: Date) -> Data {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        // Adding 0.001 to a Date can still round both timestamps to the same millisecond.
        let startMS = (startedAt.timeIntervalSince1970 * 1000).rounded()
        let endMS = max(startMS + 1, (endedAt.timeIntervalSince1970 * 1000).rounded())
        let start = formatter.string(from: Date(timeIntervalSince1970: startMS / 1000))
        let end = formatter.string(from: Date(timeIntervalSince1970: endMS / 1000))
        return Data(#"{"call_id":\#(quoted(callId)),"call_started_at":"\#(start)","call_ended_at":"\#(end)"}"#.utf8)
    }

    private struct Ack: Decodable {
        struct Result: Decodable { let ok: Bool }
        let ok: Bool
        let result: Result
    }

    static func endCallAcknowledged(_ body: Data) -> Bool {
        struct Envelope: Decodable { let ok: Bool?; let response: Ack }
        let decoder = JSONDecoder()
        if let envelope = try? decoder.decode(Envelope.self, from: body) {
            return envelope.ok != false && envelope.response.ok && envelope.response.result.ok
        }
        guard let ack = try? decoder.decode(Ack.self, from: body) else { return false }
        return ack.ok && ack.result.ok
    }

    private static func clean(_ raw: String?) -> String? {
        guard let raw else { return nil }
        let code = raw.lowercased().filter { $0.isASCII && ($0.isLowercase || $0.isNumber || "_.-".contains($0)) }
        guard !code.isEmpty, !code.contains("call_id"),
              code.range(of: #"[0-9a-f]{16}|[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}"#, options: .regularExpression) == nil
        else { return nil }
        return String(code.prefix(40))
    }

    static func errorCode(_ body: Data) -> String? {
        guard let json = try? JSONSerialization.jsonObject(with: body) else { return nil }
        return findCode(json)
    }

    private static func findCode(_ value: Any) -> String? {
        if let object = value as? [String: Any] {
            let error = object["error"] as? [String: Any]
            if let code = clean(error?["code"] as? String) ?? clean(object["code"] as? String) { return code }
            for key in object.keys.sorted() {
                if let child = object[key], let code = findCode(child) { return code }
            }
        } else if let array = value as? [Any] {
            for child in array { if let code = findCode(child) { return code } }
        }
        return nil
    }

    enum MediaLine: Equatable { case session, error(String?), other }

    static func classify(_ line: Data, callId: String) -> MediaLine {
        guard let event = try? JSONSerialization.jsonObject(with: line) as? [String: Any] else { return .other }
        switch event["type"] as? String {
        case "hatch.voice.session" where event["call_id"] as? String == callId: return .session
        case "error": return .error(findCode(event))
        default: return .other
        }
    }

    struct MediaReader {
        let callId: String
        private var line = Data()
        private var skipping = false

        init(callId: String) { self.callId = callId }

        mutating func read(_ data: Data, end: Bool) -> MediaLine {
            for byte in data {
                if byte == 10 {
                    let event = finishLine()
                    if event != .other { return event }
                } else if line.count < 32 * 1024 {
                    line.append(byte)
                } else {
                    skipping = true
                }
            }
            return end ? finishLine() : .other
        }

        private mutating func finishLine() -> MediaLine {
            defer {
                skipping = false
                line.removeAll(keepingCapacity: true)
            }
            return skipping || line.isEmpty ? .other : classify(line, callId: callId)
        }
    }

    static func verdict(status: Int, body: Data) -> Verdict {
        let code = errorCode(body)
        return status == 404 ? .notDeployed(code: code) : .refused(status: status, code: code)
    }

    enum Verdict: Equatable {
        case available(endAcknowledged: Bool)
        case notDeployed(code: String?)
        case refused(status: Int, code: String?)
        case reset(Int32), failed(String?), unconfirmed
        case noAnswer, needsWaitOnce, cannotConnect(String), notPaired

        static func verdict(status: Int, body: Data) -> Self { MuseCallProbe.verdict(status: status, body: body) }

        var text: String {
            switch self {
            case .available(let ack):
                return ack ? String(localized: "Calls work. A call started and was hung up right away.")
                    : String(localized: "A call started. It was asked to hang up right away, but the end was not confirmed.")
            case .notDeployed(let code):
                return String(localized: "Not available yet (Muse does not take calls: 404\(suffix(code))). Talking with voice messages works as before.")
            case .refused(let status, let code): return String(localized: "Muse did not take the call (\(status)\(suffix(code))).")
            case .reset(let code): return String(localized: "Muse turned the call down (reset_\(Int(code))).")
            case .failed(let code):
                guard let detail = clean(code) else { return String(localized: "The request went through, but the call did not start.") }
                return String(localized: "The request went through, but the call did not start (\(detail)).")
            case .unconfirmed: return String(localized: "The request went through, but whether the call starts could not be confirmed.")
            case .noAnswer: return String(localized: "Muse did not answer the call.")
            case .needsWaitOnce: return String(localized: "The sign-in needs renewing. Press “Check the connection” above, and try again once connected.")
            case .cannotConnect(let reason): return reason == "busy" ? String(localized: "Already checking calls.") : String(localized: "Could not connect to Muse.")
            case .notPaired: return String(localized: "Connect Muse first.")
            }
        }

        private func suffix(_ code: String?, prefix: String = " ") -> String {
            clean(code).map { prefix + $0 } ?? ""
        }

        var trace: String {
            switch self {
            case .available(let ack): return "status=2xx end_ack=\(ack)"
            case .notDeployed(let code): return "status=404" + suffix(code, prefix: " code=")
            case .refused(let status, let code): return "status=\(status)" + suffix(code, prefix: " code=")
            case .reset(let code): return "code=reset_\(code)"
            case .failed(let code): return "status=2xx code=" + (clean(code) ?? "session_failed")
            case .unconfirmed: return "status=2xx code=session_timeout"
            case .noAnswer: return "code=no_answer"
            case .needsWaitOnce: return "status=401 code=needs_wait"
            case .cannotConnect(let reason): return "code=" + (clean(reason) ?? "connection")
            case .notPaired: return "code=not_paired"
            }
        }
    }
}
