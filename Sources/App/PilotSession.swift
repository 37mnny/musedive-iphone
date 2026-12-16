#if !LAB_PAD
import Combine
import SwiftUI
import UIKit

/// The one owner of "what is Adv Pilot doing now": bringing the Cardputer and the capture up, waiting for an
/// instruction, running a plan. Everything that may send input goes through here, one at a time.
@MainActor
final class PilotSession: ObservableObject {
    enum Phase: Equatable {
        case idle
        case preparing(String)
        case ready
        case waiting
        case running(String)
    }

    struct Record: Identifiable {
        let id = UUID()
        let at: Date
        let source: String
        let plan: PilotPlan
        let report: RunReport
    }

    /// The instruction the paired bridge has always sent for the battery screen; it maps to a plan kept on the phone.
    static let batteryGoal = "Show the Battery screen in iPhone Settings. Do not change settings."
    static let batteryPlan = PilotPlan(steps: [
        .open(names: ["Settings", "設定"]),
        .tap(labels: ["Battery", "バッテリー"]),
        .see(labels: ["Low Power Mode", "View All Battery Usage", "低電力モード", "バッテリーの状態"]),
    ])

    private(set) var stepProgress = 0.0
    let link = AdvLink()
    let screen = ScreenFeed()
    let bridge = RelayBridge()
    let muse = MuseBridge()
    let keyboard = KeyboardBridgeServer()
    /// "話しかける": the one-button voice turn with Muse (TalkController.swift).
    private(set) lazy var talker = TalkController(session: self)
    private(set) lazy var workSignal = WorkSignal(session: self)
    private(set) lazy var bubble = AgentBubble(session: self, talker: talker)
    /// The session of the running app, for a shortcut that runs while Adv Pilot is in the background.
    static weak var current: PilotSession?
    // An audio intent can run before SwiftUI creates a scene.
    static let shared = PilotSession()
    let clock = HostClock()
    @Published private(set) var phase = Phase.idle
    @Published private(set) var note = "「準備して待機する」を押すと、Cardputer とつなぎ、画面を共有し、ポインタを合わせてから、Muse の指示を待ちます" { didSet { noteIsProblem = false } }
    @Published private(set) var noteIsProblem = false
    @Published private(set) var calibration: PointerCalibration?
    @Published private(set) var history = [Record]()
    @Published private(set) var waitEnds: Date?
    @Published var allowTyping = true
    /// 0 = until stopped by hand.
    @Published var waitSeconds = 0
    @Published var listenToMuse = true
    @Published var listenToBridge = true
    @Published var listenToBoard = true
    /// Why the relay could not be asked for an instruction, while waiting; nil when the last poll went through.
    @Published private(set) var bridgeProblem: String?
    private var board = BoardQueue()
    /// Muse commands being carried out right now (each may move the pointer and read the screen).
    private var commandsAtWork = 0
    /// Around the pointer adjustment, which clicks all over the screen: anything floating over it (the agent's
    /// window) has to step aside and may come back after.
    var pointerWorkBegins: (() async -> Void)?
    var pointerWorkEnds: (() async -> Void)?
    /// Answers owed to the Cardputer. Its link carries one command at a time and a plan's commands must not find it
    /// taken, so an answer goes out when nothing else is using the link.
    private var owed = [String]()
    private var answering: Task<Void, Never>?
    private let calibrator = PointerCalibrator()
    private lazy var controller = PhoneController(session: self)
    /// Stage notes of the last run (no screen text), for the diagnostics view and device tests.
    private(set) var trace = [String]()
    private var work: Task<Void, Never>?
    /// What was stopped last, until it has let go of the Cardputer and the capture.
    private var ending: Task<Void, Never>?
    private var current: UUID?
    private var leftTheFront = false
    /// What cancelled the last plan, when it was not the user's stop (that also ends the link to Muse).
    private(set) var stopCause: RunReport.StopCause?
    /// A stop that already wrote why the run ended; the cancelled run then leaves that note alone.
    private var stopNoted = false
    private var executor: PlanExecutor?
    private var watchers = Set<AnyCancellable>()

    init() {
        defer { Self.current = self }
        IntentTrace.note("session started")
        // The board repeats its state every two seconds; only a connection or a capture that was up and went away counts.
        link.$hid.removeDuplicates().dropFirst().sink { [weak self] connected in
            if !connected {
                IntentTrace.note("hid lost")
                if self?.executor != nil { self?.stopCause = .inputLost }
                self?.executor?.cancel()
                self?.dropBoardJobs()
            }
        }.store(in: &watchers)
        muse.$connected.removeDuplicates().dropFirst().sink { [weak self] connected in
            if !connected { self?.controller.gate.expireAll() }
        }.store(in: &watchers)
        screen.$isSharing.removeDuplicates().dropFirst().sink { [weak self] sharing in
            IntentTrace.note("sharing=\(sharing)")
            if !sharing { self?.interrupted("画面の共有が止まりました") }
        }.store(in: &watchers)
        link.onBoard = { [weak self] message in self?.received(message) }
        muse.onInvoke = { [weak self] command, params in
            guard let self else { return ["ok": false, "error": "session ended"] }
            if self.talker.automaticStartup {
                IntentTrace.note(CommandTrace.refused(command: command, why: "startup"))
                return ["ok": false, "error": "The iPhone is still starting screen sharing. Try again in a few seconds."]
            }
            if self.screen.isSharing, !self.link.hid || !self.link.paired, command != "device.health" {
                IntentTrace.note(CommandTrace.refused(command: command, why: "hid"))
                return ["ok": false, "error": "The Cardputer's Bluetooth input to the iPhone is not connected. "
                        + "Wait until device.health shows hid_connected true."]
            }
            if let verb = MuseActivity.verb(for: command), self.note != "Muse の操作: \(verb)" {
                self.note = "Muse の操作: \(verb)"
            }
            let canPaint = !self.screenInUse
            self.commandsAtWork += 1
            defer { self.commandsAtWork -= 1 }
            let phone = command.hasPrefix("phone.")
            let atWork = !phone && command != "device.health"
            let arrived = HostClock.seconds
            let top = phone && PhoneCommand.needsTop(command, params: params, height: Double(self.calibration?.screen.height ?? 0))
            // The wait for the result banner is the app's own, not time in line.
            let limit = PhoneCommand.queueLimit(timeout: MuseBridge.timeoutSeconds(command), command: command)
                + (top ? FinishNotifier.shared.bannerWait : 0)
            let reservation = command == "device.health" ? nil : self.controller.gate.reserve(limit: .seconds(limit))
            if atWork { self.workSignal.invoked() }
            if phone {
                await self.workSignal.begin(canPaint: canPaint, needsTop: top)
            } else if command == "camera.capture" { await self.workSignal.clearToast() }
            let result = await self.controller.handle(command: command, params: params, reservation: reservation, arrived: arrived)
            if result["ok"] as? Bool != true { IntentTrace.note(CommandTrace.failure(command: command, result: result)) }
            if phone { self.workSignal.end(ok: result["ok"] as? Bool == true) }
            // Muse may have replied while the call ran: that reply was not its answer either.
            if atWork { self.workSignal.invoked() }
            return result
        }
    }

    var busy: Bool { work != nil }
    /// The pointer is being found or moved by comparing screen frames: anything that moves on screen by itself, like
    /// the floating agent, has to hold still meanwhile.
    var screenInUse: Bool {
        if commandsAtWork > 0 || executor != nil { return true }
        switch phase {
        case .preparing, .running: return true
        case .idle, .ready, .waiting: return false
        }
    }
    private var readiness: ShareStartup.Readiness {
        .init(sharing: screen.isSharing, calibrated: calibration != nil, hid: link.hid, paired: link.paired)
    }
    var prepared: Bool { readiness.canControl }

    // MARK: Starting and stopping

    func prepareAndWait(shareFirst: Bool = false) { start(shareFirst: shareFirst) { await $0.waitForInstructions() } }
    func resumeForShortcut() { start(unseen: true) { await $0.waitForInstructions() } }
    func prepareOnly() { start { $0.phase = .ready; $0.note = "準備できました" } }
    func runLocally(_ plan: PilotPlan) {
        start { session in
            _ = await session.execute(plan, source: "この iPhone", limit: nil)
            guard !Task.isCancelled else { return }
            await session.settleAfterWork()
        }
    }

    /// Nothing is awaited any more: the capture may stay on only while Adv Pilot itself is on screen.
    private func settleAfterWork() async {
        if UIApplication.shared.applicationState == .active, readiness.canWait {
            phase = .ready
        } else {
            phase = .idle
            await screen.stop()
        }
    }
    func recalibrate() {
        guard work == nil else { return }
        calibration = nil
        UserDefaults.standard.removeObject(forKey: Self.savedCalibrationKey)
        prepareOnly()
    }

    #if DEBUG
    func reportMeasurement(_ result: String) { note = result }
    #endif

    private static let savedCalibrationKey = "pointerCalibration"

    func savedCalibration() -> PointerCalibration? {
        guard let screen = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first?.screen else { return nil }
        return SavedCalibration.decode(UserDefaults.standard.data(forKey: Self.savedCalibrationKey), screen: screen.bounds.size)
    }

    /// Preparation that needs nothing on screen, so it can run over another app: the screen sharing still runs and
    /// the pointer's calibration is known (only the app can ask for the sharing or measure the pointer).
    var canPrepareUnseen: Bool { screen.isSharing && (calibration ?? savedCalibration()) != nil }

    /// The in-app check that a click arrives where it is aimed: the pointer goes to the middle of `region` (points)
    /// and clicks once; `wasTapped` tells whether the region received it.
    func clickTest(region: CGRect, wasTapped: @escaping @MainActor () -> Bool) {
        start { session in
            defer { session.phase = session.readiness.canWait ? .ready : .idle; session.screen.measureColour(in: nil) }
            guard let calibration = session.calibration, UIApplication.shared.applicationState == .active else {
                session.note = "\(AppName.display) を開いたまま試してください"; return
            }
            session.phase = .running("クリックテスト")
            let size = calibration.screen
            session.screen.measureColour(in: CGRect(x: region.minX / size.width, y: region.minY / size.height,
                                                    width: region.width / size.width, height: region.height / size.height))
            let way = PointerMath.approach(to: CGPoint(x: region.midX, y: region.midY), calibration)
            do {
                try await session.link.send(way.fromHomeDown ? "home down" : "home")
                if way.dx != 0 { try await session.link.send("move \(way.dx) 0 \(PointerCalibration.speed)") }
                if way.dy != 0 { try await session.link.send("move 0 \(way.dy) \(PointerCalibration.speed)") }
                await session.clock.sleep(0.2)
                guard UIApplication.shared.applicationState == .active else { session.note = "\(AppName.display) から別の画面に移ったので、クリックテストをやめました"; return }
                let sentAt = session.clock.now
                try await session.link.send("click")
                var colourChanged = false
                for _ in 0..<25 {
                    await session.clock.sleep(0.1)
                    if let colour = session.screen.colour, colour.at > sentAt, colour.green > 0.5 { colourChanged = true }
                    if wasTapped(), colourChanged { break }
                }
                if wasTapped(), colourChanged { session.notePointerSeen() }
                session.note = !wasTapped() ? "クリックが赤い四角に届きませんでした。くわしく › ポインタを合わせ直す を試してください"
                    : colourChanged ? "成功: クリックが届き、共有した画面でも赤から緑に変わったのを確かめました"
                    : "クリックは届きましたが、共有した画面では色の変化を確かめられませんでした"
            } catch {
                session.note = "Cardputer から返事がありませんでした: \(error.localizedDescription)"
            }
        }
    }

    private func start(shareFirst: Bool = false, unseen: Bool = false, _ then: @escaping @MainActor (PilotSession) async -> Void) {
        guard work == nil else { return }
        let turn = UUID()
        current = turn
        let before = ending
        work = Task { [weak self] in
            await before?.value
            guard let self else { return }
            if !Task.isCancelled, await bringUp(shareFirst: shareFirst, unseen: unseen), !Task.isCancelled { await then(self) }
            // A stopped task may end after the next one has started; only the task whose turn it is clears the slot.
            if current == turn { work = nil }
        }
    }

    func stop(caller: StaticString = #function) {
        IntentTrace.note("stop by \(caller)")
        halt("止めました。画面の共有と Muse とのつながりも切りました")
    }

    /// Ends whatever is going on and leaves nothing behind that could act later: no capture, no relay that still
    /// believes the phone is waiting, no instruction in the queue.
    private func halt(_ text: String) {
        executor?.cancel()
        muse.disconnect()
        keyboard.stop()
        let stopped = work, earlier = ending
        work?.cancel(); work = nil
        waitEnds = nil
        dropBoardJobs()
        phase = .idle
        note = text
        stopNoted = true
        ending = Task { [bridge, screen] in
            await earlier?.value
            await stopped?.value
            if bridge.connected { _ = try? await bridge.next(armed: false) }
            await screen.stop()
        }
    }

    /// Screen capture runs in the background only while an instruction is awaited or carried out.
    func movedToBackground() {
        leftTheFront = true
        if case .idle = phase { Task { await screen.stop() } }
        if case .ready = phase { phase = .idle; Task { await screen.stop() } }
    }

    /// Someone brought Adv Pilot back while a plan was at work elsewhere: the plan would go on clicking on this screen.
    func cameToFront() {
        guard leftTheFront, executor != nil else { return }
        stopCause = .appOpened
        executor?.cancel()
        note = "\(AppName.display) を開いたので、動いていた手順を止めました"
        stopNoted = true
    }

    private func interrupted(_ reason: String) {
        guard phase != .idle else { return }
        halt(reason)
        noteIsProblem = true
    }

    // MARK: Bring-up

    private func bringUp(shareFirst: Bool, unseen: Bool) async -> Bool {
        if unseen && !canPrepareUnseen { return false }
        let startingShare = shareFirst && !screen.isSharing
        if startingShare {
            guard await requestSharing() else { return false }
        }
        if !link.hid || !link.paired {
            phase = .preparing("Cardputer とつないでいます")
            link.find()
            guard await until(15, { self.link.hid && self.link.paired }) else {
                if startingShare { await screen.stop() }
                return fail("Cardputer に接続できません。電源と、iPhone の Bluetooth 設定での接続を確認してください")
            }
        }
        if !screen.isSharing {
            guard !unseen, await requestSharing() else { return false }
        }
        if calibration == nil { calibration = savedCalibration() }
        if calibration == nil {
            guard !unseen else { return false }
            phase = .preparing("シートを閉じると、ポインタ合わせを始めます")
            // The system sheet floats over this app; clicks sent before it is gone would land on it.
            guard await until(60, { UIApplication.shared.applicationState == .active }),
                  await stays(0.8, { UIApplication.shared.applicationState == .active }) else {
                return fail("\(AppName.display) が画面に出ていないので、ポインタを合わせられませんでした")
            }
            guard await calibratePointer() else { return false }
        }
        return !Task.isCancelled
    }

    private func requestSharing() async -> Bool {
        phase = .preparing("画面の共有を用意しています")
        guard await until(5, { self.screen.mayAsk && UIApplication.shared.applicationState == .active }) else {
            return fail("\(AppName.display) を開いてください")
        }
        let startup = talker.automaticStartup
        if startup && (!link.hid || !link.paired) {
            phase = .preparing("Cardputer とつないでいます")
            link.find()
            // Bound the extra wait before offering manual consent if the board is offline.
            _ = await until(6, { self.link.hid && self.link.paired })
        }
        guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { return fail("\(AppName.display) を開いてください") }
        var reason: String?
        if startup {
            calibration = savedCalibration()
            let target = ShareStartup.Layout.current?.registeredPoint != nil
            switch ShareStartup.preflight(connected: link.hid && link.paired, calibrated: calibration != nil, target: target) {
            case .offline:
                guard calibration != nil else { return fail("ポインタ合わせには Cardputer が要ります") }
                reason = "Cardputer がつながっていません"
            case .calibrate:
                talker.preparationHint("ポインタを合わせています。画面に触れずにお待ちください")
                guard await calibratePointer() else { return false }
                if !target { reason = "この表示の設定（言語・文字の大きさなど）では、まだ自動で押せません" }
            case .unmeasured: reason = "この表示の設定（言語・文字の大きさなど）では、まだ自動で押せません"
            case .automatic: break
            }
        }
        guard !Task.isCancelled, UIApplication.shared.applicationState == .active else { return fail("\(AppName.display) を開いてください") }
        let point = startup && reason == nil ? pickerPoint : nil
        phase = .preparing("画面の共有を始めます。画面に触れずにお待ちください")
        let manualLayout = startup && point == nil ? ShareStartup.Layout.current : nil
        let outcome = await presentPicker(at: point)
        guard !Task.isCancelled else { return false }
        switch pickerState {
        case .missing:
            IntentTrace.note("picker missing")
            await screen.stop()
            return fail("共有のシートが出ませんでした。もう一度押してください")
        case .presented:
            let prefix = startup ? (reason ?? outcome ?? "途中で画面が変わりました") + "。" : ""
            let hint = prefix + "「\(SystemPath.shareEntireScreen())」を押してください" + (startup ? "（丸ボタンでやめられます）" : "")
            phase = .preparing(hint)
            talker.preparationHint(hint)
        case .finished: break
        }
        // A selection callback can follow the foreground transition. Give it one second to arrive.
        var missingSince: Double?
        guard await until(90, {
            if !self.screen.choosing { return true }
            guard self.pickerState == .missing else { missingSince = nil; return false }
            if let missingSince { return self.clock.now - missingSince >= 1 }
            missingSince = self.clock.now
            return false
        }) else {
            await screen.stop()
            return fail("画面の共有が始まりませんでした。もう一度押してください")
        }
        guard !Task.isCancelled else { return false }
        if pickerState == .missing {
            await screen.stop()
            return fail("共有のシートが閉じました。もう一度押してください")
        }
        if startup, screen.isSharing {
            phase = .preparing("シートが残ったら、シートの外をタップしてください")
            talker.preparationHint("シートが残ったら、外をタップしてください")
            await closeDisplaySheet(manualLayout: manualLayout)
        }
        return screen.isSharing || fail(screen.message)
    }

    private func calibratePointer() async -> Bool {
        await pointerWorkBegins?()
        let adjusted = await talker.withStartupInput { await self.adjustPointer() }
        await pointerWorkEnds?()
        return adjusted && !Task.isCancelled
    }

    private func adjustPointer() async -> Bool {
        phase = .preparing("ポインタが見えるか確かめています")
        let key = SetupProgress.Key.pointerSeen
        // Only a miss is kept from the probe: any change on screen (a clock, a banner) can pass it.
        if await pointerShows() == false {
            UserDefaults.standard.set(false, forKey: key)
            return fail("ポインタが画面に出ていません。\(SystemPath.text(.assistiveTouch)) をオンにしてから、もう一度押してください")
        }
        phase = .preparing("ポインタを合わせています")
        switch await calibrator.run(hands: link, clock: clock) {
        case .success(let found):
            notePointerSeen()
            calibration = found
            UserDefaults.standard.set(SavedCalibration.encode(found), forKey: Self.savedCalibrationKey)
        case .failure(.noClick):
            UserDefaults.standard.set(false, forKey: key)
            return fail("クリックが届きません。\(SystemPath.text(.assistiveTouch)) がオンか確かめてください")
        case .failure(.notFrontmost): return fail("ポインタ合わせの途中で \(AppName.display) から別の画面に移りました。もう一度押してください")
        case .failure(.inputFailed): return fail("Cardputer から返事がありませんでした")
        case .failure(.implausible): return fail("ポインタの動きを測れませんでした。画面に触れずに、もう一度押してください")
        }
        return true
    }

    private func fail(_ text: String) -> Bool {
        phase = .idle
        note = text
        noteIsProblem = true
        return false
    }

    private func until(_ seconds: Double, _ condition: () -> Bool) async -> Bool {
        let end = clock.now + seconds
        while !condition() {
            guard clock.now < end, !Task.isCancelled else { return false }
            await clock.sleep(0.1)
        }
        return true
    }

    private func stays(_ seconds: Double, _ condition: () -> Bool) async -> Bool {
        let end = clock.now + seconds
        while clock.now < end {
            guard condition(), !Task.isCancelled else { return false }
            await clock.sleep(0.1)
        }
        return true
    }

    // MARK: Waiting for instructions

    private func waitForInstructions() async {
        dropBoardJobs()
        phase = .waiting
        waitEnds = waitSeconds > 0 ? Date().addingTimeInterval(Double(waitSeconds)) : nil
        note = "Muse がこの iPhone の画面を見て、操作できます。使い終わったら「止める」を押してください"
        keyboard.start()
        if listenToMuse, muse.paired { muse.connect() }
        var nextLookup: Double?
        while !Task.isCancelled, readiness.canWait, waitEnds.map({ $0 > Date() }) ?? true {
            guard prepared else {
                if nextLookup == nil { note = "Cardputer がつながるのを待っています。それまで Muse は何もできません" }
                // A BLE scan gives up after 12 s. Retry only while still waiting for instructions.
                if nextLookup.map({ clock.now >= $0 }) ?? true {
                    link.find()
                    nextLookup = clock.now + 15
                }
                await clock.sleep(0.5)
                continue
            }
            if nextLookup != nil {
                nextLookup = nil
                note = "Cardputer がつながりました。指示を待っています"
            }
            if listenToMuse, muse.paired, !muse.connected { muse.connect() }
            if talker.automaticStartup { await clock.sleep(0.1); continue }
            #if DEBUG
            if prepared, await handleDebugCommandIfPresent() {
                guard !Task.isCancelled else { return }
                phase = .waiting
                continue
            }
            #endif
            if let job = board.start() {
                await handle(job)
                guard !Task.isCancelled else { return }
                phase = .waiting
                continue
            }
            if listenToBridge, bridge.connected {
                do {
                    let job = try await bridge.next(armed: true)
                    bridgeProblem = nil
                    if let job {
                        await handle(job)
                        guard !Task.isCancelled else { return }
                        phase = .waiting
                        continue
                    }
                } catch {
                    bridgeProblem = error.localizedDescription
                }
            }
            #if DEBUG
            for _ in 0..<3 {
                await clock.sleep(0.3)
                if prepared, await handleDebugCommandIfPresent() {
                    guard !Task.isCancelled else { return }
                    phase = .waiting
                    break
                }
            }
            #else
            await clock.sleep(1)
            #endif
        }
        bridgeProblem = nil
        muse.disconnect()
        keyboard.stop()
        guard !Task.isCancelled else { return }
        dropBoardJobs()
        if bridge.connected { _ = try? await bridge.next(armed: false) }
        waitEnds = nil
        note = "待つ時間が過ぎたので、待機をやめました"
        await settleAfterWork()
    }

    private func handle(_ job: RelayBridge.Job) async {
        let left = Double(job.expires) - Date().timeIntervalSince1970
        let plan = job.goal == Self.batteryGoal ? Self.batteryPlan : try? PlanText.parse(job.goal)
        // 10 s: below this not even the shortest plan can finish and still report before the job expires.
        guard let plan, left > 10 else {
            await report(job, "blocked")
            return
        }
        let result = await execute(plan, source: "連携サービス", limit: left - 4)
        await report(job, result.outcome.rawValue)
    }

    /// An instruction from the Cardputer counts only while the user has the app waiting for one. A line the board
    /// repeats is not a second instruction: it is ignored while the first is waiting or at work, and given the
    /// first one's answer afterwards.
    private func received(_ message: BoardLine.Message) {
        switch message {
        case .job(let job):
            switch board.receipt(for: job) {
            case .known: break
            case .answered(let outcome): answer(job, outcome)
            case .new:
                guard phase == .waiting, prepared, !talker.automaticStartup, listenToBoard else { answer(job, .blocked); return }
                board.add(job)
            }
        case .cancel(let id):
            if let job = board.withdraw(id) {
                answer(job, .blocked)
            } else if board.atWork?.id == id {
                // The run ends as stopped and is answered as not verified.
                executor?.cancel()
            }
        }
    }

    private func handle(_ job: BoardJob) async {
        var outcome = RunReport.Outcome.blocked
        if let plan = try? PlanText.parse(job.planText) {
            outcome = await execute(plan, source: "Cardputer", limit: nil).outcome
        }
        answer(job, outcome)
    }

    /// An instruction that was not started is answered and forgotten: left in the queue it would run at the next wait.
    private func dropBoardJobs() {
        for job in board.drain() { answer(job, .blocked) }
    }

    private func answer(_ job: BoardJob, _ outcome: RunReport.Outcome) {
        board.answered(job, outcome)
        owed.append(BoardLine.done(job, outcome))
        guard answering == nil else { return }
        answering = Task { [weak self] in
            // A board that is gone is owed nothing; one that is there gets every answer, however long a plan keeps the link.
            while let self, let line = owed.first, link.hid {
                if linkIsFree {
                    owed.removeFirst()
                    try? await link.send(line)
                } else {
                    await clock.sleep(0.2)
                }
            }
            self?.owed = []
            self?.answering = nil
        }
    }

    private var linkIsFree: Bool {
        guard link.hid, !link.busy, executor == nil else { return false }
        switch phase {
        case .idle, .ready, .waiting: return true
        case .preparing, .running: return false
        }
    }

    /// Reported from its own task: a run that was cut short must still tell the agent what happened.
    private func report(_ job: RelayBridge.Job, _ state: String) async {
        let bridge = bridge
        let sent = await Task { (try? await bridge.finish(job, state: state)) != nil }.value
        note = sent ? "連携サービスに結果を返しました（\(state)）" : "連携サービスへ結果を返せませんでした"
    }

    // MARK: Running a plan

    func execute(_ plan: PilotPlan, source: String, limit: Double?) async -> RunReport {
        guard let calibration, prepared else {
            return RunReport(outcome: .blocked, reason: .captureLost, failedStep: nil, steps: [])
        }
        let runner = PlanExecutor(hands: link, eyes: screen, clock: clock, calibration: calibration,
                                  policy: SafetyPolicy(allowTyping: allowTyping))
        executor = runner
        stopNoted = false
        stopCause = nil
        // A plan asked for by Muse while waiting runs inside the wait: afterwards it is still waiting.
        let waitingBefore = phase == .waiting
        leftTheFront = UIApplication.shared.applicationState == .background
        let count = plan.steps.count
        stepProgress = 1 / Double(max(1, count))
        defer { stepProgress = 0 }
        phase = .running("手順 1/\(count)")
        runner.onStep = { [weak self] index in
            self?.stepProgress = Double(index + 1) / Double(max(1, count))
            self?.phase = .running("手順 \(index + 1)/\(count)")
        }
        trace = []
        // An answer to the Cardputer may be on its way; the plan's first command must not run into it.
        _ = await until(2) { !self.link.busy }
        let began = clock.now
        runner.trace = { [weak self] line in
            guard let self else { return }
            trace.append(String(format: "%.1fs %@", clock.now - began, line))
        }
        // 25 s to get going plus 15 s per step covers the slowest path measured (searching back through an app's pages).
        let budget = min(limit ?? .infinity, min(150, 25 + 15 * Double(count)))
        screen.onUnsettled = runner.trace
        let report = await runner.run(plan, deadline: clock.now + budget)
        screen.onUnsettled = nil
        IntentTrace.note(report.traceLine(of: count))
        // The runner's notes hold stage names, counts and positions, never text read from the screen.
        if report.outcome != .verified { for line in trace.suffix(12) { IntentTrace.note("plan| " + line) } }
        #if DEBUG
        if let failed = report.failedStep, [.labelNotFound, .notSeen, .labelAmbiguous].contains(report.reason) {
            var asked = Set<String>()
            if case .tap(let labels) = plan.steps[failed] { asked = Set(labels.map(ScreenText.fold)) }
            if case .see(let labels) = plan.steps[failed] { asked = Set(labels.map(ScreenText.fold)) }
            for line in screen.store.nearMisses(asked) { trace.append("near miss " + line) }
        }
        #endif
        executor = nil
        if waitingBefore, case .running = phase { phase = .waiting }
        screen.want([])
        history.insert(Record(at: Date(), source: source, plan: plan, report: report), at: 0)
        if history.count > 20 { history.removeLast() }
        if report.reason == .cancelled && stopNoted { return report }
        note = report.outcome == .verified ? "完了しました（画面で確認済み）" : "中止しました: \(report.reason.explanation)"
        noteIsProblem = report.outcome != .verified
        return report
    }

    #if DEBUG
    private func handleDebugCommandIfPresent() async -> Bool {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let cmdURL = caches.appendingPathComponent("debug-cmd.json")
        guard let data = try? Data(contentsOf: cmdURL) else { return false }
        try? FileManager.default.removeItem(at: cmdURL)
        guard let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let command = obj["command"] as? String else { return true }
        let id = (obj["id"] as? String) ?? ""
        let params = (obj["params"] as? [String: Any]) ?? [:]
        phase = .running("Debug: \(command)")
        note = "実行中: \(command)"
        let result = await controller.handle(command: command, params: params)
        let out: [String: Any] = ["id": id, "command": command, "result": result]
        if let outData = try? JSONSerialization.data(withJSONObject: out, options: [.sortedKeys]) {
            let resURL = caches.appendingPathComponent("debug-res.json")
            try? outData.write(to: resURL, options: .atomic)
        }
        return true
    }
    #endif
}

extension RunReport.Reason {
    var explanation: String {
        switch self {
        case .ok: "問題なし"
        case .policy: "安全のため実行しない操作が含まれています"
        case .cancelled: "途中で止めました"
        case .deadline: "時間切れ"
        case .captureLost: "画面の共有が止まりました"
        case .inputFailed: "Cardputer から返事がありませんでした"
        case .homeNotReached: "ホーム画面に戻れませんでした"
        case .searchNotOpened: "検索を開けませんでした"
        case .appNotFound: "検索結果にアプリが見つかりません"
        case .appNotOpened: "アプリが開いたことを確認できません"
        case .labelNotFound: "指定の文字が画面に見つかりません"
        case .labelAmbiguous: "指定の文字が複数あり、どれを押すか決められません"
        case .pointerNotConfirmed: "ポインタの位置を確認できないため押しませんでした"
        case .targetMoved: "押す直前に画面が変わったため押しませんでした"
        case .notSeen: "結果の画面を確認できません"
        case .noEffect: "操作しても画面が変わりませんでした"
        case .nothingChecked: "最後の操作の結果を確かめる手順（SEE）がありません"
        }
    }
}
#endif
