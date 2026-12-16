var setup = SetupProgress()
for paired in [false, true] {
    setup.musePaired = paired
    for seen in [false, true] {
        for automated in [false, true] {
            expectEqual(setup.shouldOpenOnLaunch(seen: seen, automated: automated), !(paired || seen || automated))
        }
    }
}
setup = SetupProgress()
expectEqual(setup.doneCount, 0)
setup.microphone = .denied
// The hints follow the checklist: AssistiveTouch, then Muse, then the permissions.
expectEqual(setup.homeHint, .assistiveTouchOff)
setup.assistiveTouch = true
expectEqual(setup.homeHint, .museNotPaired)
setup.musePaired = true
expectEqual(setup.homeHint, .microphoneDenied)
setup.microphone = .granted
expectEqual(setup.homeHint, .liveActivitiesOff)
setup.liveActivities = true
expectEqual(setup.homeHint, nil)
expectEqual(setup.doneCount, 2)
setup.notifications = .denied
expect(setup.done(.permissions))
setup.keyboardSeen = true
setup.roundButtonUsed = true
setup.boardSeen = true
expectEqual(setup.doneCount, setup.total)
expect(setup.allDone)
expectEqual(setup.total, SetupProgress.Item.allCases.count)

var permissions = setup
permissions.liveActivities = false
expect(!permissions.done(.permissions))
expect(!permissions.allDone)
permissions = setup
permissions.notifications = .granted
expect(permissions.done(.permissions))
permissions.microphone = .denied
expect(!permissions.done(.permissions))
permissions.microphone = .unknown
expect(!permissions.done(.permissions))
permissions = setup
permissions.notifications = .unknown
expect(!permissions.done(.permissions))

for api in [false, true] {
    for pointer in [false, true] {
        var state = SetupProgress()
        state.musePaired = true
        state.liveActivities = true
        state.assistiveTouch = SetupProgress.assistiveTouchOn(api: api, pointerSeen: pointer)
        expectEqual(state.done(.assistiveTouch), api || pointer)
        expectEqual(state.homeHint, api || pointer ? nil : .assistiveTouchOff)
    }
}

// The checklist runs in the order it is done in: the board first, the keyboard last.
expectEqual(SetupProgress.Item.allCases, [.board, .assistiveTouch, .muse, .permissions, .roundButton, .keyboard])
expectEqual(SetupProgress.Item.allCases.map(\.tag), ["board", "touch", "muse", "voice", "button", "keyboard"])

// A round button or a keyboard that MuseDive set up itself counts before it is first used.
var handedOver = SetupProgress()
expect(!handedOver.done(.roundButton) && !handedOver.done(.keyboard))
handedOver.roundButtonAssigned = true
handedOver.keyboardEnabled = true
expect(handedOver.done(.roundButton) && handedOver.done(.keyboard))

// "Let MuseDive set up the rest" needs the board and a pointer that works.
var helper = SetupProgress()
expect(!helper.canSetUpRest)
helper.boardSeen = true
expect(!helper.canSetUpRest)
helper.assistiveTouch = true
expect(helper.canSetUpRest)
helper.boardSeen = false
expect(!helper.canSetUpRest)
finish("SetupProgress")
