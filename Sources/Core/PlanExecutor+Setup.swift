import Foundation
import CoreGraphics

/// Runs a setup script (SetupScript.swift) with the same hands, eyes and checks as a plan. Every step goes by text
/// read off the screen at rest; nothing is pressed where its label was not seen spelled out.
extension PlanExecutor {
    struct SetupStop: Error { let reason: SetupReason }
    /// A label as a setup step found it: which of the labels it was, where, and on which reading.
    struct Spot { let label: String; let rect: CGRect; let reading: ScreenReading }

    /// Where a navigation bar ends (98 pt of 844): its title and back button repeat labels of the page's rows.
    static let navigationBarBottom = 0.12
    /// Where a list row's switch is across the screen (about 324...374 pt of 390), and half its height (31 pt of 844).
    static let switchSpan = 0.83...0.96
    static let switchHalfHeight = 0.018

    /// The page under the navigation bar, clear of the home bar.
    var contentRegion: CGRect {
        let top = Self.navigationBarBottom, region = tuning.tapRegion
        return CGRect(x: region.minX, y: top, width: region.width, height: region.maxY - top)
    }

    /// `open` brings up a page outside the phone's screens (the app's settings, a link); false when it could not.
    func runSetup(_ script: SetupScript, context: SetupContext, deadline: Double,
                  open: (SetupLink) async -> Bool) async -> SetupResult {
        if script.need == .liveActivitiesOff, context.liveActivitiesEnabled {
            return SetupResult(task: script.task, outcome: .skipped, seconds: [])
        }
        self.deadline = deadline
        eyes.want(ScreenRules.systemLabels.union(script.labels))
        do {
            try await command("reset")
            try await rest()
        } catch {
            return SetupResult(task: script.task, outcome: .failed(Self.reason(error), step: nil), seconds: [])
        }
        var seconds = [Double](), changed = false, settled = false
        for (index, step) in script.steps.enumerated() {
            onStep?(index)
            let started = clock.now
            let effect: SetupEffect
            do { effect = try await carryOut(step, open: open) } catch {
                seconds.append(clock.now - started)
                try? await hands.send("reset")
                return SetupResult(task: script.task, outcome: .failed(Self.reason(error), step: index), seconds: seconds)
            }
            seconds.append(clock.now - started)
            if effect == .alreadyDone { settled = true; break }
            if effect == .changed { changed = true }
        }
        try? await hands.send("reset")
        return SetupResult(task: script.task, outcome: changed && !settled ? .done : .alreadyDone, seconds: seconds)
    }

    private static func reason(_ error: Error) -> SetupReason {
        if let stop = error as? Stop { return .run(stop.reason) }
        return (error as? SetupStop)?.reason ?? .run(.inputFailed)
    }

    enum SetupEffect { case nothing, changed, alreadyDone }

    private func carryOut(_ step: SetupStep, open: (SetupLink) async -> Bool) async throws -> SetupEffect {
        switch step {
        case .plan(let step):
            try await perform(step)
        case .doneIf(let labels, let band, let wait):
            if try await present(labels, at: band, wait: wait) != nil { trace?("setup: already done"); return .alreadyDone }
        case .expect(let labels, let band, let wait):
            guard try await present(labels, at: band, wait: wait) != nil else { throw Stop(reason: .notSeen) }
        case .ensure(let labels, let wait, let otherwise):
            guard try await present(labels, wait: wait) == nil else { return .nothing }
            trace?("setup: not shown, \(otherwise.count) steps to get there")
            var effect = SetupEffect.nothing
            for step in otherwise {
                if try await carryOut(step, open: open) == .changed { effect = .changed }
            }
            guard try await present(labels, wait: tuning.seeTimeout) != nil else { throw Stop(reason: .notSeen) }
            return effect
        case .tapShown(let labels, let wait):
            guard let spot = try await present(labels, wait: wait, toPress: true) else { throw Stop(reason: .labelNotFound) }
            try await press(spot, of: labels, at: { $0 }, .click)
            return .changed
        case .tapIfPresent(let labels, let wait):
            guard let spot = try await present(labels, wait: wait, toPress: true) else { return .nothing }
            try await press(spot, of: labels, at: { $0 }, .click)
            return .changed
        case .hold(let labels, let band, let offset, let ms):
            try await hold(labels, at: band, offsetPoints: offset, ms: ms)
            return .changed
        case .switchOn(let labels, let accept):
            return try await switchOn(labels, accept: accept) ? .changed : .nothing
        case .scrollToFind(let labels, let maxScrolls):
            _ = try await scrollToFind(labels, maxScrolls: maxScrolls)
        case .openURL(let url):
            try await bringUp(.url(url), open)
        case .openAppSettings:
            try await bringUp(.appSettings, open)
        }
        return .nothing
    }

    // MARK: Primitives

    /// The first of `labels` (in their order) that shows below the navigation bar within `wait` seconds, on a screen
    /// at rest. Unlike SEE it asks for no change: it says what is there, also when it was there all along.
    /// `band`: only a label there counts. `toPress`: the label is to be pressed, so it has to show in one place only.
    func present(_ labels: [String], at band: SetupBand? = nil, wait: Double, toPress: Bool = false) async throws -> Spot? {
        var match = SpotMatch.none
        let reading = try await comesToShow(within: wait, lead: 0) { reading in
            match = self.match(labels, at: band, on: reading)
            return match != .none
        }
        guard let reading else { trace?("present: none"); return nil }
        switch match {
        case .one(let label, let rect):
            trace?(String(format: "present: one at (%.3f, %.3f)", rect.midX, rect.midY))
            return Spot(label: label, rect: rect, reading: reading)
        case .many(let label, let rect, let count):
            trace?("present: \(count) matches")
            guard !toPress else { throw Stop(reason: .labelAmbiguous) }
            return Spot(label: label, rect: rect, reading: reading)
        case .none:
            return nil
        }
    }

    /// Clicks a label only if it shows; true when it was clicked.
    func tapIfPresent(_ labels: [String], wait: Double) async throws -> Bool {
        try await carryOut(.tapIfPresent(labels, wait: wait), open: { _ in false }) == .changed
    }

    /// Presses and holds for `ms` at a point `offset` (points) away from a label's centre.
    func hold(_ labels: [String], at band: SetupBand? = nil, offsetPoints offset: CGVector, ms: Int) async throws {
        guard let spot = try await present(labels, at: band, wait: tuning.loadTime, toPress: true) else { throw Stop(reason: .labelNotFound) }
        let size = calibration.screen, region = tuning.tapRegion
        try await press(spot, of: labels, in: band, at: { label in
            let target = label.offsetBy(dx: offset.dx / size.width, dy: offset.dy / size.height)
            guard region.contains(CGPoint(x: target.midX, y: target.midY)) else { throw SetupStop(reason: .outOfReach) }
            return target
        }, .hold(ms: ms))
    }

    /// Makes sure the switch on the row of a label is on; true when it had to be clicked. When `accept` is given, the
    /// switch asks first: it counts as on only once one of `accept` (the alert's button) has been clicked, because iOS
    /// may slide the switch on while it asks.
    func switchOn(_ labels: [String], accept: [String] = []) async throws -> Bool {
        var spot = try await scrollToFind(labels, maxScrolls: 4, toPress: true)
        for attempt in 0..<2 {
            switch try await switchState(beside: spot.rect) {
            case .on: return false
            case .unknown: throw SetupStop(reason: .switchUnreadable)
            case .off: break
            }
            do {
                try await press(spot, of: [spot.label], at: switchRect(beside:), .click, retries: 0)
                break
            } catch let stop as Stop where stop.reason == .targetMoved && attempt == 0 {
                // The switch may have turned by itself: it is read again before another click.
                try await rest()
                guard let again = try await present([spot.label], wait: tuning.loadTime, toPress: true) else { throw stop }
                spot = again
            }
        }
        var asking = !accept.isEmpty, wait = 2.0
        let until = clock.now + tuning.seeTimeout
        repeat {
            if asking, let answer = try await present(accept, wait: wait, toPress: true) {
                try await press(answer, of: accept, at: { $0 }, .click)
                asking = false
            }
            wait = 0
            if !asking, let row = try await present([spot.label], wait: 0), try await switchState(beside: row.rect) == .on { return true }
            await clock.sleep(0.3)
        } while clock.now < until
        throw SetupStop(reason: .switchStayedOff)
    }

    /// The label on this screen or further down its list.
    func scrollToFind(_ labels: [String], maxScrolls: Int, toPress: Bool = false) async throws -> Spot {
        if let spot = try await present(labels, wait: tuning.loadTime, toPress: toPress) { return spot }
        for _ in 0..<maxScrolls {
            guard try await scroll(.down) > tuning.strokeMoved else { break }
            if let spot = try await present(labels, wait: 0, toPress: toPress) { return spot }
        }
        throw Stop(reason: .labelNotFound)
    }

    // MARK: Helpers

    private enum SpotMatch: Equatable { case none, one(String, CGRect), many(String, CGRect, Int) }

    private func match(_ labels: [String], at band: SetupBand?, on reading: ScreenReading) -> SpotMatch {
        let shown = reading.hits.filter {
            $0.exact && !isBanner($0, on: reading) && contentRegion.contains(CGPoint(x: $0.rect.midX, y: $0.rect.midY))
        }
        let marks = band.map { band in
            let names = Set(band.labels.map(ScreenText.fold))
            return shown.filter { names.contains($0.text) }.map(\.rect)
        }
        for label in labels {
            let folded = ScreenText.fold(label)
            var hits = shown.filter { $0.text == folded }
            if let band, let marks { hits = hits.filter { band.admits($0.rect, marks: marks) } }
            switch ScreenRules.label(hits, labels: [label], within: contentRegion) {
            case .one(let rect): return .one(label, rect)
            case .many(let count): return .many(label, hits[0].rect, count)
            case .none: continue
            }
        }
        return .none
    }

    /// Clicks or holds at a place worked out from a label (`at`); when the label moved before the press it is looked
    /// for afresh (in `band`), up to `retries` times.
    private func press(_ spot: Spot, of labels: [String], in band: SetupBand? = nil, at place: (CGRect) throws -> CGRect,
                       _ press: Press, retries: Int = 1) async throws {
        var spot = spot
        for attempt in 0...retries {
            let target = try place(spot.rect)
            do {
                try mustNotBeRisky(spot.rect, on: spot.reading)
                try await click(target, seenOn: spot.reading.grid, labels: [spot.label], within: contentRegion,
                                beside: target != spot.rect, press: press)
                noteChange(since: spot.reading, click: target)
                return
            } catch let stop as Stop where stop.reason == .targetMoved && attempt < retries {
                try await rest()
                guard let again = try await present(labels, at: band, wait: tuning.loadTime, toPress: true) else { throw stop }
                spot = again
            }
        }
        throw Stop(reason: .targetMoved)
    }

    private func switchRect(beside label: CGRect) -> CGRect {
        CGRect(x: Self.switchSpan.lowerBound, y: label.midY - Self.switchHalfHeight,
               width: Self.switchSpan.upperBound - Self.switchSpan.lowerBound, height: 2 * Self.switchHalfHeight)
    }

    private func switchState(beside label: CGRect) async throws -> SwitchState {
        try check()
        let colour = await eyes.colour(in: switchRect(beside: label), newerThan: clock.now, timeout: 1)
        try check()
        let state = SwitchState(colour)
        trace?("switch: \(state)")
        return state
    }

    private func bringUp(_ link: SetupLink, _ open: (SetupLink) async -> Bool) async throws {
        let before = try await look()
        guard await open(link) else { throw SetupStop(reason: .linkNotOpened) }
        try check()
        _ = try await afterAction(lead: tuning.launchLead, timeout: 4)
        noteChange(since: before, click: nil)
    }
}
