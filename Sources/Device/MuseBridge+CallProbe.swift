#if !LAB_PAD
import Foundation

extension MuseBridge {
    func checkAdmission() async -> MuseCallProbe.Verdict {
        guard let record, paired else { return .notPaired }
        let (vms, status) = await fetchVMs(for: record)
        if status == 401 { return .needsWaitOnce }
        guard let selected = MuseVMSelector.select(from: vms, preferred: record.preferred_vm_id) else {
            return .cannotConnect("vm")
        }
        var url = URLComponents()
        url.scheme = "wss"
        url.host = MuseServerHosts.noiseHost(record.noise_host)
        url.path = "/v1/noise"
        url.queryItems = [URLQueryItem(name: "vm_id", value: selected.sessionId),
                          URLQueryItem(name: "app_id", value: MuseCallProbe.appId)]
        guard let endpoint = url.url else { return .cannotConnect("url") }
        var request = URLRequest(url: endpoint)
        request.setValue("Bearer \(selected.vm.vmAuthToken)", forHTTPHeaderField: "Authorization")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        let session = URLSession(configuration: config)
        let socket = session.webSocketTask(with: request)
        socket.maximumMessageSize = 4 * 1024 * 1024
        socket.resume()
        defer {
            socket.cancel(with: .goingAway, reason: nil)
            session.invalidateAndCancel()
        }
        let handshakeLimit = Task {
            try await Task.sleep(for: .seconds(20))
            socket.cancel()
        }
        defer { handshakeLimit.cancel() }
        do {
            let initiator = MuseNoiseXXInitiator()
            try initiator.initialize()
            try await socket.send(.data(initiator.writeMessage1()))
            while true {
                if case .data(let data) = try await socket.receive() {
                    _ = try initiator.readMessage2(data)
                    break
                }
            }
            try await socket.send(.data(initiator.writeMessage3()))
            let (send, recv) = try initiator.split()
            handshakeLimit.cancel()
            guard paired, self.record?.node_id == record.node_id else { return .notPaired }
            let probe = CallSocket(socket, MuseNoiseTransport(send: send, recv: recv))
            return try await probe.run(deviceId: record.node_id)
        } catch {
            return .cannotConnect("noise")
        }
    }
}

@MainActor
private final class CallSocket {
    private let socket: URLSessionWebSocketTask
    private let transport: MuseNoiseTransport
    private let callId = UUID().uuidString.lowercased()
    private let started = Date()

    init(_ socket: URLSessionWebSocketTask, _ transport: MuseNoiseTransport) {
        self.socket = socket
        self.transport = transport
    }

    private func headers(_ content: String, accept: String) -> [MuseHeader] {
        [MuseHeader(key: "x-request-id", value: "advpilot-" + UUID().uuidString.lowercased()),
         MuseHeader(key: "x-app-id", value: MuseCallProbe.appId),
         MuseHeader(key: "content-type", value: content),
         MuseHeader(key: "accept", value: accept)]
    }

    private func send(_ frames: [Data]) async throws {
        for frame in frames { try await socket.send(.data(frame)) }
    }

    func run(deviceId: String) async throws -> MuseCallProbe.Verdict {
        let opened = try transport.startStreamRequest(method: "POST", path: MuseCallProbe.path(callId: callId),
            headers: headers("application/x-ndjson; charset=utf-8", accept: "application/x-ndjson"))
        try await send(opened.frames)
        let body = MuseCallProbe.admission(callId: callId, deviceId: deviceId)
        let reader = Task { await readFrames() }
        defer { reader.cancel() }
        let verdict: MuseCallProbe.Verdict
        do {
            try await send(transport.encryptBodyChunk(streamId: opened.streamId, data: body, endBody: false))
            let head = try await responseHead(opened.streamId, seconds: MuseCallProbe.headSeconds)
            let status = Int(head.status)
            if (200..<300).contains(status) {
                verdict = await waitForSession(head, stream: opened.streamId)
            } else {
                let data = await collect(head, stream: opened.streamId, seconds: 2)
                verdict = MuseCallProbe.verdict(status: status, body: data ?? Data())
            }
        } catch HeadError.timeout {
            verdict = .noAnswer
        } catch HeadError.reset(let code) {
            verdict = .reset(code)
        } catch {
            verdict = .cannotConnect("connection")
        }
        let acknowledged = await endCall(opened.streamId)
        if case .available = verdict { return .available(endAcknowledged: acknowledged) }
        return verdict
    }

    private func waitForSession(_ head: MuseApplicationResponse, stream: Int64) async -> MuseCallProbe.Verdict {
        var reader = MuseCallProbe.MediaReader(callId: callId)
        func consume(_ data: Data, end: Bool) -> MuseCallProbe.Verdict? {
            switch reader.read(data, end: end) {
            case .session: return .available(endAcknowledged: false)
            case .error(let code): return .failed(code)
            case .other: return end ? .failed(nil) : nil
            }
        }
        let timer = deadline(MuseCallProbe.readySeconds)
        defer { timer.cancel() }
        if let result = consume(head.body, end: head.endBody) { return result }
        for await event in events.stream {
            switch event {
            case .timeout(phase): return .unconfirmed
            case .frame(let frame) where frame.streamId == stream:
                switch frame.payload {
                case .reset(let reset): return .failed("reset_\(reset.code.rawValue)")
                case .bodyChunk(let chunk):
                    if let result = consume(chunk.data, end: chunk.endBody) { return result }
                default: continue
                }
            default: continue
            }
        }
        return .cannotConnect("connection")
    }

    private func endCall(_ stream: Int64) async -> Bool {
        let limit = Task {
            try await Task.sleep(for: .seconds(MuseCallProbe.endCallSeconds))
            socket.cancel()
        }
        defer { limit.cancel() }
        do {
            try? await send(transport.encryptReset(streamId: stream))
            let body = MuseCallProbe.endCallBody(callId: callId, startedAt: started, endedAt: Date())
            let end = try transport.encryptHttpRequest(method: "POST", path: "/voice/end-call", body: body,
                headers: headers("application/json", accept: "application/json"))
            try await send(end.frames)
            let head = try await responseHead(end.streamId, seconds: MuseCallProbe.endCallSeconds)
            guard (200..<300).contains(head.status) else { return false }
            guard let data = await collect(head, stream: end.streamId, seconds: MuseCallProbe.endCallSeconds) else {
                return false
            }
            return MuseCallProbe.endCallAcknowledged(data)
        } catch { return false }
    }

    // A timed-out admission must leave the same reader alive for end-call and preserve Noise nonce order.
    // Unbounded: a live call streams audio frames until the reset lands, and a dropped frame would stop the reader
    // before the end-call's answer. The probe lasts at most about a minute and a half.
    private enum Event { case frame(MuseServiceFrame), timeout(Int) }
    private let events = AsyncStream<Event>.makeStream(bufferingPolicy: .unbounded)
    private var phase = 0

    private func readFrames() async {
        defer { events.continuation.finish() }
        do {
            while !Task.isCancelled {
                guard case .data(let data) = try await socket.receive(),
                      let frame = try transport.decryptFrame(data) else { continue }
                guard case .enqueued = events.continuation.yield(.frame(frame)) else { return }
            }
        } catch { return }
    }

    private func deadline(_ seconds: Double) -> Task<Void, Error> {
        phase += 1
        return Task { [phase] in
            try await Task.sleep(for: .seconds(seconds))
            events.continuation.yield(.timeout(phase))
        }
    }

    private enum HeadError: Error { case timeout, reset(Int32) }

    private func responseHead(_ stream: Int64, seconds: Double) async throws -> MuseApplicationResponse {
        let timer = deadline(seconds)
        defer { timer.cancel() }
        for await event in events.stream {
            switch event {
            case .timeout(phase): throw HeadError.timeout
            case .frame(let frame) where frame.streamId == stream:
                if case .response(let head) = frame.payload { return head }
                if case .reset(let reset) = frame.payload { throw HeadError.reset(reset.code.rawValue) }
            default: continue
            }
        }
        throw URLError(.networkConnectionLost)
    }

    private func collect(_ head: MuseApplicationResponse, stream: Int64, seconds: Double) async -> Data? {
        guard head.body.count <= 4096 else { return nil }
        var data = head.body
        if head.endBody { return data }
        let timer = deadline(seconds)
        defer { timer.cancel() }
        for await event in events.stream {
            switch event {
            case .timeout(phase): return nil
            case .frame(let frame) where frame.streamId == stream:
                guard case .bodyChunk(let chunk) = frame.payload,
                      chunk.data.count <= 4096 - data.count else { return nil }
                data.append(chunk.data)
                if chunk.endBody { return data }
            default: continue
            }
        }
        return nil
    }
}
#endif
