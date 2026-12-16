struct SetupProgress: Equatable {
    enum Permission: Equatable { case unknown, granted, denied }
    /// In the order the checklist shows them, which is the order they can be done in: MuseDive needs the board and
    /// the pointer before it can set up the round button and the keyboard by itself.
    enum Item: CaseIterable {
        case board, assistiveTouch, muse, permissions, roundButton, keyboard

        /// The short lowercase label of the row.
        var tag: String {
            switch self {
            case .board: "board"
            case .assistiveTouch: "touch"
            case .muse: "muse"
            case .permissions: "voice"
            case .roundButton: "button"
            case .keyboard: "keyboard"
            }
        }
    }
    enum Hint: Equatable { case museNotPaired, assistiveTouchOff, microphoneDenied, liveActivitiesOff }
    /// Stored keys: renaming one forgets what an installed app has seen.
    enum Key { static let seen = "setup.seen", boardSeen = "setup.cardputerSeen",
               pointerSeen = "setup.pointerSeen", roundButtonUsed = "setup.roundButtonUsed", keyboardSeen = "setup.keyboardSeen",
               roundButtonAssigned = "setup.roundButtonAssigned", keyboardEnabled = "setup.keyboardEnabled" }
    var musePaired = false, boardSeen = false, assistiveTouch = false
    var microphone = Permission.unknown, notifications = Permission.unknown
    var liveActivities = false, roundButtonUsed = false, keyboardSeen = false
    /// MuseDive saw the shortcut on the Single-Tap row / both keyboard switches on after setting them itself.
    var roundButtonAssigned = false, keyboardEnabled = false

    static func assistiveTouchOn(api: Bool, pointerSeen: Bool) -> Bool {
        api || pointerSeen
    }

    func done(_ item: Item) -> Bool {
        switch item {
        case .board: boardSeen
        case .assistiveTouch: assistiveTouch
        case .muse: musePaired
        case .permissions: microphone == .granted && notifications != .unknown && liveActivities
        case .roundButton: roundButtonUsed || roundButtonAssigned
        case .keyboard: keyboardSeen || keyboardEnabled
        }
    }

    /// MuseDive can set up the rest itself once its board has connected and the pointer works.
    var canSetUpRest: Bool { boardSeen && assistiveTouch }

    var doneCount: Int { Item.allCases.filter(done).count }
    var total: Int { Item.allCases.count }
    var allDone: Bool { doneCount == total }
    var homeHint: Hint? {
        if !assistiveTouch { return .assistiveTouchOff }
        if !musePaired { return .museNotPaired }
        if microphone == .denied { return .microphoneDenied }
        return liveActivities ? nil : .liveActivitiesOff
    }

    func shouldOpenOnLaunch(seen: Bool, automated: Bool) -> Bool { !seen && !automated && !musePaired }
}
