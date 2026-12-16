struct SetupProgress: Equatable {
    enum Permission: Equatable { case unknown, granted, denied }
    enum Item: CaseIterable { case muse, cardputer, assistiveTouch, permissions, roundButton, keyboard }
    enum Hint: Equatable { case museNotPaired, assistiveTouchOff, microphoneDenied, liveActivitiesOff }
    enum Key { static let seen = "setup.seen", cardputerSeen = "setup.cardputerSeen",
               pointerSeen = "setup.pointerSeen", roundButtonUsed = "setup.roundButtonUsed", keyboardSeen = "setup.keyboardSeen" }
    var musePaired = false, cardputerSeen = false, assistiveTouch = false
    var microphone = Permission.unknown, notifications = Permission.unknown
    var liveActivities = false, roundButtonUsed = false, keyboardSeen = false

    static func assistiveTouchOn(api: Bool, pointerSeen: Bool) -> Bool {
        api || pointerSeen
    }

    func done(_ item: Item) -> Bool {
        switch item {
        case .muse: musePaired
        case .cardputer: cardputerSeen
        case .assistiveTouch: assistiveTouch
        case .permissions: microphone == .granted && notifications != .unknown && liveActivities
        case .roundButton: roundButtonUsed
        case .keyboard: keyboardSeen
        }
    }

    var doneCount: Int { Item.allCases.filter(done).count }
    var total: Int { Item.allCases.count }
    var allDone: Bool { doneCount == total }
    var homeHint: Hint? {
        if !musePaired { return .museNotPaired }
        if !assistiveTouch { return .assistiveTouchOff }
        if microphone == .denied { return .microphoneDenied }
        return liveActivities ? nil : .liveActivitiesOff
    }

    func shouldOpenOnLaunch(seen: Bool, automated: Bool) -> Bool { !seen && !automated && !musePaired }
}
