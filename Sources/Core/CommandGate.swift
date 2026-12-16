import Foundation

@MainActor
final class CommandGate {
    @MainActor
    final class Ticket {
        let deadline: ContinuousClock.Instant
        var expired = false
        var wake: CheckedContinuation<Void, Never>?
        init(_ deadline: ContinuousClock.Instant) { self.deadline = deadline }
    }

    private var pending = [Ticket]()
    private var occupied = false

    // Reserved before the work cue's wait, so arrival order holds across it.
    func reserve(limit: Duration = .seconds(20)) -> Ticket {
        let ticket = Ticket(.now + limit)
        pending.append(ticket)
        return ticket
    }

    func enter(_ ticket: Ticket) async -> Bool {
        if !ticket.expired, occupied || pending.first !== ticket {
            let timer = Task {
                do { try await Task.sleep(until: ticket.deadline, clock: .continuous) }
                catch { return }
                ticket.wake?.resume()
                ticket.wake = nil
            }
            await withCheckedContinuation { ticket.wake = $0 }
            timer.cancel()
        }
        guard !occupied, pending.first === ticket, ContinuousClock.now < ticket.deadline, !ticket.expired, !Task.isCancelled else {
            pending.removeAll { $0 === ticket }
            wakeNext()
            return false
        }
        pending.removeFirst()
        occupied = true
        return true
    }

    /// Muse went away: what was queued for it would run with no one to take the result.
    func expireAll() {
        let gone = pending
        pending.removeAll()
        for ticket in gone {
            ticket.expired = true
            ticket.wake?.resume()
            ticket.wake = nil
        }
    }

    func leave() {
        occupied = false
        wakeNext()
    }

    private func wakeNext() {
        guard !occupied, let ticket = pending.first else { return }
        ticket.wake?.resume()
        ticket.wake = nil
    }
}
