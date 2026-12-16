#if !LAB_PAD
import Combine
import Darwin
import Foundation

/// Loopback-only (`127.0.0.1:47821`) POSIX TCP HTTP server hosted inside Adv Pilot while waiting/running.
/// Using a direct BSD socket bound to `INADDR_LOOPBACK` avoids `NWListener.requiredLocalEndpoint` quirks
/// on iOS and keeps `127.0.0.1:47821` deterministically reachable from `AgentFlickKeyboard.appex`.
@MainActor
final class KeyboardBridgeServer: ObservableObject {
    @Published private(set) var running = false
    @Published private(set) var extensionSeen = false
    /// In English: it also goes to Muse (phone.type, device.health). `statusText` is the same for the screen.
    @Published private(set) var lastStatus = "Waiting (not connected)"
    @Published private(set) var statusText = String(localized: "Waiting (not connected)")
    @Published private(set) var lastError: String?

    private let state = KeyboardBridgeState()
    private let acceptQueue = DispatchQueue(label: "gg.neighbor.advpilot.keyboard-accept", qos: .userInitiated)
    private let ioQueue = DispatchQueue(label: "gg.neighbor.advpilot.keyboard-io", qos: .userInitiated, attributes: .concurrent)
    private let fdLock = NSLock()
    private var listenFD: Int32 = -1
    private var ackWaiters = [String: CheckedContinuation<KeyboardTypeAck?, Never>]()

    func start() {
        fdLock.lock()
        let alreadyOpen = listenFD >= 0
        fdLock.unlock()
        guard !alreadyOpen else { return }

        let fd = Darwin.socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else {
            let err = String(cString: strerror(errno))
            running = false
            lastError = "socket: \(err)"
            show("Could not start: socket (\(err))", String(localized: "Could not start: socket (\(err))"))
            return
        }

        var yes: Int32 = 1
        _ = setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))
        _ = setsockopt(fd, SOL_SOCKET, SO_REUSEPORT, &yes, socklen_t(MemoryLayout<Int32>.size))
        _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in()
        addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_port = KeyboardBridgeConfig.port.bigEndian
        addr.sin_addr = in_addr(s_addr: INADDR_LOOPBACK.bigEndian)

        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                Darwin.bind(fd, sa, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bindResult == 0 else {
            let code = errno
            let err = String(cString: strerror(code))
            Darwin.close(fd)
            running = false
            lastError = "bind(\(KeyboardBridgeConfig.port)): \(err) (\(code))"
            show("Could not start: bind (\(code))", String(localized: "Could not start: bind (\(Int(code)))"))
            return
        }

        guard Darwin.listen(fd, 16) == 0 else {
            let code = errno
            let err = String(cString: strerror(code))
            Darwin.close(fd)
            running = false
            lastError = "listen: \(err) (\(code))"
            show("Could not start: listen (\(code))", String(localized: "Could not start: listen (\(Int(code)))"))
            return
        }

        fdLock.lock()
        listenFD = fd
        fdLock.unlock()

        running = true
        lastError = nil
        if !extensionSeen {
            show("Waiting (127.0.0.1:\(KeyboardBridgeConfig.port))", String(localized: "Waiting (127.0.0.1:\(Int(KeyboardBridgeConfig.port)))"))
        }

        acceptQueue.async { [weak self] in
            self?.acceptLoop(listenFD: fd)
        }
    }

    func stop() {
        fdLock.lock()
        let fd = listenFD
        listenFD = -1
        fdLock.unlock()
        if fd >= 0 {
            Darwin.shutdown(fd, SHUT_RDWR)
            Darwin.close(fd)
        }
        running = false
        state.clear()
        let pending = ackWaiters
        ackWaiters.removeAll()
        for (_, cont) in pending {
            cont.resume(returning: nil)
        }
    }

    func enqueue(_ request: KeyboardTypeRequest) {
        if !running { start() }
        state.enqueue(request)
    }

    func clear(id: String) {
        state.clear(id: id)
        if let waiter = ackWaiters.removeValue(forKey: id) {
            waiter.resume(returning: nil)
        }
    }

    func isClaimed(id: String) -> Bool {
        state.isClaimed(id: id)
    }

    func withdrawUnclaimed(id: String) -> Bool {
        state.withdrawUnclaimed(id: id)
    }

    /// Wall-clock time of the extension's last request; it polls every 0.1 s while it is on screen.
    var lastPollAt: Double? { state.lastSeenAt }

    /// Waits up to `timeout` seconds for the keyboard extension to acknowledge `id`.
    func waitForAck(id: String, timeout: Double) async -> KeyboardTypeAck? {
        if let ack = state.receivedAck(id: id) { return ack }
        return await withCheckedContinuation { cont in
            ackWaiters[id] = cont
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(max(50, Int(timeout * 1000))))
                if let pending = self?.ackWaiters.removeValue(forKey: id) {
                    pending.resume(returning: nil)
                }
            }
        }
    }

    // MARK: - Loopback BSD socket worker (off-main queues)

    nonisolated private func acceptLoop(listenFD: Int32) {
        while true {
            var peer = sockaddr_in()
            var peerLen = socklen_t(MemoryLayout<sockaddr_in>.size)
            let clientFD = withUnsafeMutablePointer(to: &peer) { ptr in
                ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sa in
                    Darwin.accept(listenFD, sa, &peerLen)
                }
            }
            if clientFD < 0 {
                if errno == EINTR { continue }
                break
            }
            // Extra defense: accept strictly loopback peers only.
            guard peer.sin_addr.s_addr == INADDR_LOOPBACK.bigEndian else {
                Darwin.close(clientFD)
                continue
            }
            ioQueue.async { [weak self] in
                self?.handleClient(fd: clientFD)
            }
        }
        Task { @MainActor [weak self] in
            self?.clearListenFDIfMatching(listenFD)
        }
    }

    private func show(_ english: String, _ shown: String) {
        lastStatus = english
        statusText = shown
    }

    private func clearListenFDIfMatching(_ fd: Int32) {
        let stillSame: Bool = fdLock.withLock {
            let match = listenFD == fd
            if match { listenFD = -1 }
            return match
        }
        if stillSame {
            Darwin.close(fd)
            running = false
        }
    }

    nonisolated private func handleClient(fd: Int32) {
        defer { Darwin.close(fd) }
        var yes: Int32 = 1
        _ = setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &yes, socklen_t(MemoryLayout<Int32>.size))
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        _ = setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))
        _ = setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

        var buffer = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)

        while true {
            let n = Darwin.recv(fd, &chunk, chunk.count, 0)
            if n <= 0 {
                if n < 0 && errno == EINTR { continue }
                return
            }
            buffer.append(contentsOf: chunk[0..<n])

            switch KeyboardBridgeHTTP.parse(buffer) {
            case .incomplete:
                continue
            case .invalid:
                sendAll(fd: fd, data: KeyboardBridgeHTTP.response(status: 400, reason: "Bad Request"))
                return
            case .complete(let request):
                let routed = KeyboardBridgeHTTP.route(request, state: state)
                sendAll(fd: fd, data: routed.response)
                let matchedAck = routed.matchedAck
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.extensionSeen = true
                    if let ack = matchedAck {
                        switch ack.inserted {
                        case true?: self.show("Linked (typed \(ack.insertedLength) characters last)", String(localized: "Linked (typed \(ack.insertedLength) characters last)"))
                        case false?: self.show("Linked (stopped before inserting)", String(localized: "Linked (stopped before inserting)"))
                        case nil: self.show("Linked (typing not confirmed)", String(localized: "Linked (typing not confirmed)"))
                        }
                        if let waiter = self.ackWaiters.removeValue(forKey: ack.id) {
                            waiter.resume(returning: ack)
                        }
                    } else {
                        self.show("Linked (types without switching apps)", String(localized: "Linked (types without switching apps)"))
                    }
                }
                return
            }
        }
    }

    nonisolated private func sendAll(fd: Int32, data: Data) {
        data.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var sent = 0
            while sent < data.count {
                let n = Darwin.send(fd, base.advanced(by: sent), data.count - sent, 0)
                if n <= 0 {
                    if n < 0 && errno == EINTR { continue }
                    break
                }
                sent += n
            }
        }
    }
}
#endif
