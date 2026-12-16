#if !LAB_PAD
import AVKit
import SwiftUI
import UIKit

/// The floating agent: Adv Pilot's own "AssistiveTouch" for Muse. iOS lets no app draw over other apps except
/// through picture in picture, so the agent is a small video window that stays over every app. Its face shows the
/// turn (AgentFace); its play/pause button is the one button (AgentPress): it talks, sends or stops by the turn.
@MainActor
final class AgentBubble: NSObject, ObservableObject {
    /// The home screen and the shortcut bring the agent up only while this is true. Off: talking through the window
    /// stopped working on the device, so it is set aside and the code kept for a return.
    static let offered = false
    static var restingStatus: String { String(localized: "With the avatar out, Muse's face floats over every app.") }
    static var floatingStatus: String {
        String(localized: "Floating. Tap the window and press ⏸ to talk, and again to send. Push the window to the screen edge to hide it.")
    }

    /// Asked for: the microphone is held open, and the window is up or comes up when the user leaves the app.
    @Published private(set) var active = false
    @Published private(set) var floating = false
    @Published private(set) var status = AgentBubble.restingStatus
    let view = AgentLayerView()
    private unowned let session: PilotSession
    private unowned let talker: TalkController
    private let painter = AgentPainter()
    private var pip: AVPictureInPictureController?
    private var timer: Timer?
    private var notice: (text: String, until: Date)?
    private var showing = false
    private var restoring = false
    /// The window was closed by the app itself, to come back after the pointer adjustment.
    private var stepping = false
    private var steppedAside = false
    /// iOS refused a start: one more try (AgentStart.afterRefusal), when the app is next active if it is not now.
    private var triedAgain = false
    private var retryWhenActive = false
    private var retry: Task<Void, Never>?
    private var floatPending = false
    private var starting = false
    /// Since when the pilot has left the screen alone (nil while it works): the window changes only after a calm.
    private var calmSince: Date?
    /// 2 s: Muse's commands come one after another; a change in the short gap between two would land in the next
    /// one's reading of the screen.
    static let calmSeconds = 2.0
    /// A press made iOS show the window as paused; told again that it plays once the screen is calm.
    private var playbackStale = false

    init(session: PilotSession, talker: TalkController) {
        self.session = session
        self.talker = talker
        super.init()
        view.onWindow = { [weak self] in self?.paint() }
        session.pointerWorkBegins = { [weak self] in await self?.stepAside() }
        session.pointerWorkEnds = { [weak self] in await self?.comeBack() }
        let center = NotificationCenter.default
        // A microphone that a call or Siri closed over another app can only be opened again from the app.
        center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.active else { return }
                if !self.talker.micOpen { _ = self.talker.keepMicOpen() }
                if self.retryWhenActive {
                    self.retryWhenActive = false
                    self.floatAgain(after: .zero)
                }
            }
        }
        // Left the app but no window came up: no microphone open behind the user's back with nothing on screen.
        center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(2))
                guard let self, self.active, !self.floating, UIApplication.shared.applicationState == .background else { return }
                if self.talker.state != .idle { self.talker.cancel() }
                self.talker.closeMic()
            }
        }
    }

    /// A press on the window can start a turn: prepared, and the microphone still open.
    private var ready: Bool { talker.preparedHere && talker.micOpen }

    /// Opens the microphone, gets everything ready (in the app, where the screen-sharing sheet can show) and puts
    /// the agent over the screen. Also what the shortcut does when the window is not up.
    func show() async {
        IntentTrace.note("bubble show active=\(active ? 1 : 0) prepared=\(talker.preparedHere ? 1 : 0) app=\(Self.appState)")
        guard !showing, !floating else { return }
        showing = true
        defer { showing = false }
        if active {
            // Asked for, but the window is down (sent back into the app, or the preparation went away meanwhile).
            if !talker.micOpen { _ = talker.keepMicOpen() }
            if !talker.preparedHere {
                await prepareAgain()
            } else if !session.screenInUse, !stepping, !steppedAside {
                triedAgain = false
                await floatWhenSteady()
            }
            return
        }
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            status = String(localized: "This iPhone cannot show the avatar (Picture in Picture is not available)")
            return
        }
        guard await VoiceRecorder.permitted() else {
            status = String(localized: "The microphone is not allowed. Turn on \(SystemPath.text(.appMicrophone)).")
            return
        }
        active = true
        TalkAudio.holdOpen = true
        guard talker.keepMicOpen() else {
            hide()
            status = String(localized: "Could not open the microphone")
            return
        }
        startFrames()
        makeController()
        await prepareThenFloat()
    }

    /// The preparation went away while the agent was up (the board or the screen sharing stopped). The window
    /// steps aside during the pointer adjustment by itself (stepAside).
    func prepareAgain() async {
        guard active, !talker.preparedHere, !session.busy else { return }
        await prepareThenFloat()
    }

    func hide(caller: StaticString = #function) {
        IntentTrace.note("bubble hide by \(caller)")
        active = false
        retryWhenActive = false
        retry?.cancel()
        // A turn under way would go on listening, sending and acting with no window left to stop it.
        if talker.state != .idle { talker.cancel() }
        stopFrames()
        pip?.canStartPictureInPictureAutomaticallyFromInline = false
        if pip?.isPictureInPictureActive == true { pip?.stopPictureInPicture() }
        talker.closeMic()
        TalkAudio.holdOpen = false
        if !talker.speaking { TalkAudio.release() }
        floating = false
        status = Self.restingStatus
        painter.reset()
    }

    // MARK: Picture in picture

    func didFloat(_ controller: AVPictureInPictureController) {
        guard active else { controller.stopPictureInPicture(); return }
        floating = true
        triedAgain = false
        retryWhenActive = false
        retry?.cancel()
        IntentTrace.note("bubble floated")
        if let calmSince, Date().timeIntervalSince(calmSince) >= Self.calmSeconds { paint() }
        status = AgentBubble.floatingStatus
    }

    /// Sent back into the app: the agent waits to float again when the user leaves. Closed with ✕: it goes away, and
    /// the microphone closes with it.
    func didLand() {
        floating = false
        let (stepped, restored) = (stepping, restoring)
        (stepping, restoring) = (false, false)
        IntentTrace.note("bubble landed restored=\(restored ? 1 : 0) stepped=\(stepped ? 1 : 0)")
        guard active, !stepped else { return }
        if restored { status = String(localized: "Back in the app. The avatar comes up again when you go to the Home Screen or another app.") } else { hide() }
    }

    func failedToFloat(_ reason: String) {
        guard active, !floating else { return }
        switch AgentStart.afterRefusal(triedAgain: triedAgain) {
        case .retryWhenActive:
            triedAgain = true
            status = String(localized: "Bringing the avatar up again")
            if UIApplication.shared.applicationState == .active { floatAgain(after: .seconds(1)) } else { retryWhenActive = true }
        case .giveUp:
            hide()
            status = String(localized: "Could not show the avatar: \(reason)")
        }
    }

    func willRestore() { restoring = true }

    private func makeController() {
        guard pip == nil else { return }
        let source = AVPictureInPictureController.ContentSource(sampleBufferDisplayLayer: view.displayLayer, playbackDelegate: self)
        let controller = AVPictureInPictureController(contentSource: source)
        controller.delegate = self
        controller.requiresLinearPlayback = true
        pip = controller
    }

    /// Prepared before the window may come up: the pointer adjustment clicks all over the screen, and a click on the
    /// window would land there instead of on the adjustment's cover (or press its button).
    private func prepareThenFloat() async {
        var askedForIt = false
        while active, !talker.preparedHere {
            if !session.busy {
                // Something else that had the session (a click test, a run) is over: now this preparation.
                guard !askedForIt else { break }
                status = String(localized: "Preparing. The avatar comes up when it is done.")
                session.prepareAndWait()
                askedForIt = true
            }
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard active else { return }
        guard talker.preparedHere else {
            hide()
            status = String(localized: "Could not prepare: \(session.note)")
            return
        }
        if session.muse.paired, !session.muse.connected { session.muse.connect() }
        triedAgain = false
        await floatWhenSteady()
        if active, !floating, !retryWhenActive, !triedAgain {
            status = String(localized: "Ready. The avatar comes up when you go to the Home Screen or another app.")
        }
    }

    /// After a manual share the system sheet stays over the app, and iOS starts picture in picture only from an
    /// active scene: wait until the app has been in front for a steady moment (AgentStart).
    private func floatWhenSteady() async {
        guard active, !floating, !floatPending else { return }
        floatPending = true
        defer { floatPending = false }
        if UIApplication.shared.applicationState != .active { status = String(localized: "Tap outside the sharing sheet and the avatar comes up") }
        guard await Self.untilSteadyActive(while: { [weak self] in self?.active == true && self?.floating == false },
                                           ready: { [weak self] in self?.mayFloat == true }) else {
            didNotFloat()
            return
        }
        await float(when: { [weak self] in self?.mayFloat == true })
    }

    /// A try still under way (waiting, or watching its start) would swallow this one: it goes after that.
    private func floatAgain(after delay: Duration) {
        retry?.cancel()
        retry = Task { [weak self] in
            try? await Task.sleep(for: delay)
            while self?.floatPending == true, !Task.isCancelled { try? await Task.sleep(for: .milliseconds(100)) }
            guard !Task.isCancelled else { return }
            await self?.floatWhenSteady()
        }
    }

    /// Not up this time: again when the app is next in front, or iOS floats it as the user leaves the app.
    private func didNotFloat() {
        guard active, !floating else { return }
        if UIApplication.shared.applicationState != .active {
            retryWhenActive = true
        } else if talker.preparedHere {
            status = String(localized: "Ready. The avatar comes up when you go to the Home Screen or another app.")
        }
    }

    /// Coming up by itself (not after the pointer work) needs a prepared, calm screen: the window and its strip in
    /// the app must not change under the pilot's reading or the pointer adjustment.
    private var mayFloat: Bool {
        guard let calmSince, talker.preparedHere, !session.screenInUse, !stepping, !steppedAside else { return false }
        return Date().timeIntervalSince(calmSince) >= Self.calmSeconds
    }

    private func float(when mayStart: () -> Bool = { true }) async {
        guard let pip, !floating, !starting, UIApplication.shared.applicationState == .active else { return }
        starting = true
        defer { starting = false }
        // The layer may hold no frame yet (painting waits for a calm screen) or one from before the preparation.
        if !session.screenInUse {
            painter.reset()
            paint()
        }
        // A controller made a moment ago cannot start yet; iOS says when it can. Starting before that fails.
        for _ in 0..<50 where active && !floating && !pip.isPictureInPicturePossible {
            try? await Task.sleep(for: .milliseconds(100))
        }
        IntentTrace.note("bubble float possible=\(pip.isPictureInPicturePossible ? 1 : 0) app=\(Self.appState)")
        guard active, !floating, UIApplication.shared.applicationState == .active, pip.isPictureInPicturePossible,
              mayStart() else {
            didNotFloat()
            return
        }
        pip.startPictureInPicture()
        for _ in 0..<20 where active && !floating { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func stepAside() async {
        pip?.canStartPictureInPictureAutomaticallyFromInline = false
        guard floating, let pip else { return }
        stepping = true
        steppedAside = true
        pip.stopPictureInPicture()
        for _ in 0..<30 where floating { try? await Task.sleep(for: .milliseconds(100)) }
    }

    private func comeBack() async {
        guard steppedAside else { return }
        steppedAside = false
        guard active, session.calibration != nil else { return }
        await float()
    }

    /// The window's button: see AgentPress. The window always plays, so a press is a "pause"; it counts only if the
    /// window is still up a moment later: AVKit also sends "pause" on its own when the window closes.
    func pressed(playing: Bool) async {
        playbackStale = true
        guard active, floating, !playing else { return }
        try? await Task.sleep(for: .milliseconds(300))
        pressIfFloating()
    }

    /// The window's button pressed from elsewhere (the shortcut). False when no window is up to press.
    @discardableResult
    func pressIfFloating() -> Bool {
        guard case let .press(action) = AgentShortcut.on(talker.state, active: active, floating: floating,
                                                        ready: ready, pilotAtWork: session.screenInUse) else { return false }
        switch action {
        case .talk, .send: talker.talk()
        case .stop: talker.cancel()
        case .wait: notice = (AgentFace.busyNotice, Date().addingTimeInterval(3))
        case .needsApp:
            notice = (AgentFace.needsAppNotice, Date().addingTimeInterval(5))
            status = talker.preparedHere
                ? String(localized: "The microphone stopped (after a call or Siri). Opening the app brings it back.")
                : String(localized: "Preparation has run out. Press “Prepare again”.")
        }
        playbackStale = false
        pip?.invalidatePlaybackState()
        return true
    }

    // MARK: Frames

    private func startFrames() {
        timer?.invalidate()
        // Match the board’s 25 fps.
        let timer = Timer(timeInterval: 0.04, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func stopFrames() {
        timer?.invalidate()
        timer = nil
        calmSince = nil
    }

    private func tick() {
        if session.screenInUse { calmSince = nil } else if calmSince == nil { calmSince = Date() }
        // While the pilot finds and moves the pointer the window holds still: no new picture, no button change, and it
        // does not fly out as Muse leaves the app. A single changed frame in the middle of a search misleads it.
        guard let calmSince, Date().timeIntervalSince(calmSince) >= Self.calmSeconds else { return }
        paint()
        guard let pip else { return }
        let mayFloatByItself = active && !floating && ready
        if pip.canStartPictureInPictureAutomaticallyFromInline != mayFloatByItself {
            pip.canStartPictureInPictureAutomaticallyFromInline = mayFloatByItself
        }
        if playbackStale {
            playbackStale = false
            pip.invalidatePlaybackState()
        }
    }

    func paintWorkingFrame() {
        calmSince = nil
        if floating { paint(working: true) }
    }

    private func paint(working: Bool = false) {
        guard active, floating || (UIApplication.shared.applicationState == .active &&
            talker.state == .idle && view.window != nil && !view.isHidden) else { return }
        let renderer = view.displayLayer.sampleBufferRenderer
        if renderer.status == .failed || renderer.requiresFlushToResumeDecoding {
            renderer.flush()
            painter.reset()
        }
        let still = working || UIAccessibility.isReduceMotionEnabled
        let source = still ? nil : MuseDisplay.shared.live(session.displayFace)
        var face = working ? AgentFace.working : source?.face ?? session.displayFace
        if !working, let notice, notice.until > Date() { face.caption = notice.text }
        if let frame = painter.frame(face, image: source?.image ?? AgentFacePainter.still(face)) {
            renderer.enqueue(frame)
        }
    }
}
#endif
