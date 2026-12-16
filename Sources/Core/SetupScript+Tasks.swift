import Foundation
import CoreGraphics

/// What the screens of the setup say, in English and in Japanese. Positions on them are only approximate on another
/// iPhone, so every step goes by text.
enum SetupLabels {
    static let app = [AppName.display]
    static let settings = ["Settings", "設定"]
    static let accessibility = ["Accessibility", "アクセシビリティ"]
    static let touch = ["Touch", "タッチ"]
    static let assistiveTouch = [SystemPath.name(.assistiveTouch, japanese: false)]
    static let singleTap = both(.singleTap)
    static let apps = ["Apps", "アプリ"]
    static let keyboards = both(.appKeyboards)
    static let liveActivities = both(.appLiveActivities)
    static let fullAccess = ["Allow Full Access", "フルアクセスを許可"]
    static let allow = ["Allow", "許可"]
    static let newShortcut = ["New Shortcut", "新規ショートカット"]

    /// The library shortcut that runs the talk intent, by the names Shortcuts gives it: made from the App Shortcut,
    /// its first phrase (TalkIntent.swift's `PilotShortcuts` must keep these as its first phrases); made by hand from
    /// the action, the intent's title. A name without the app's or Muse's ("話しかける") may be another app's shortcut.
    /// The first one shown is the one chosen.
    static let talkShortcutNames = [AppName.display + "に話しかける", "Talk to " + AppName.display, "Museに話しかける", "Talk to Muse"]
    static let talkShortcuts = talkShortcutNames.flatMap(spacings)
    /// The App Shortcut's tile on the app's page in Shortcuts: its short title.
    static let talkTile = ["話しかける", "Talk", "Talk to " + AppName.display]
    /// The heading the app's page in Shortcuts shows once a library shortcut uses the app.
    static let myShortcuts = spacings("マイ" + AppName.display + "ショートカット") + ["My " + AppName.display + " Shortcuts"]

    /// The reader puts a space where Latin letters meet Japanese ("マイ MuseDiveショートカット"), or does not.
    static func spacings(_ text: String) -> [String] {
        var variants = [""]
        var previous: Character?
        for character in text {
            if let previous, !previous.isWhitespace, !character.isWhitespace, previous.isASCII != character.isASCII {
                variants = variants.flatMap { [$0, $0 + " "] }
            }
            variants = variants.map { $0 + String(character) }
            previous = character
        }
        return variants
    }

    private static func both(_ place: SystemPath.Place) -> [String] {
        [SystemPath.name(place, japanese: false), SystemPath.name(place, japanese: true)]
    }
}

extension SetupScript {
    static let all = SetupTask.allCases.map(script(for:))

    static func script(for task: SetupTask) -> SetupScript {
        switch task {
        case .createShortcut: createShortcut
        case .assignSingleTap: assignSingleTap
        case .keyboard: keyboard
        case .liveActivities: liveActivities
        }
    }

    /// Starts on the app's page in Shortcuts, which the app opens. A short tap on the tile would run the talk intent;
    /// a long press on its icon (not on its title) offers to make a library shortcut of it.
    static let createShortcut = SetupScript(task: .createShortcut, need: .always, steps: [
        // The page has come up: the heading (a shortcut the owner named like the tile shows twice) or the tile.
        .expect(SetupLabels.myShortcuts + SetupLabels.talkTile, wait: 6),
        // The heading shows for a shortcut of any of the app's actions; the talk shortcut is listed under it.
        .doneIf(SetupLabels.talkShortcuts, at: .below(SetupLabels.myShortcuts), wait: 1),
        // A shortcut listed under the heading may be named like the tile.
        // 44 pt: from the middle of the tile's title up to the middle of its icon. 1 s is twice what iOS needs for a long press.
        .hold(SetupLabels.talkTile, at: .above(SetupLabels.myShortcuts), offsetPoints: CGVector(dx: 0, dy: -44), ms: 1000),
        .tapShown(SetupLabels.newShortcut, wait: 3),
        // The new shortcut usually opens in its editor; going back shows the app's page with the heading.
        .ensure(SetupLabels.myShortcuts, wait: 2, otherwise: [.plan(.back)]),
    ])

    /// AssistiveTouch's switch is never touched: off, there is no pointer.
    static let assignSingleTap = SetupScript(task: .assignSingleTap, need: .always, steps: [
        .plan(.open(names: SetupLabels.settings)),
        .plan(.tap(labels: SetupLabels.accessibility)),
        .plan(.tap(labels: SetupLabels.touch)),
        .plan(.tap(labels: SetupLabels.assistiveTouch)),
        .scrollToFind(SetupLabels.singleTap, maxScrolls: 2),
        .doneIf(SetupLabels.talkShortcuts, at: .onRowOf(SetupLabels.singleTap), wait: 0.5),
        .plan(.tap(labels: SetupLabels.singleTap)),
        // The library's shortcuts are listed last, under all the actions of the system.
        .scrollToFind(SetupLabels.talkShortcuts, maxScrolls: 12),
        .tapShown(SetupLabels.talkShortcuts, wait: 1),
        // The list may stay open with the choice ticked, or go back by itself.
        .ensure(SetupLabels.singleTap, wait: 1.5, otherwise: [.plan(.back)]),
        .expect(SetupLabels.talkShortcuts, at: .onRowOf(SetupLabels.singleTap), wait: 3),
    ])

    static let keyboard = SetupScript(task: .keyboard, need: .always, steps: [
        .openAppSettings,
        onAppPage,
        .plan(.tap(labels: SetupLabels.keyboards)),
        .switchOn(SetupLabels.app),
        .switchOn(SetupLabels.fullAccess, accept: SetupLabels.allow),
    ])

    static let liveActivities = SetupScript(task: .liveActivities, need: .liveActivitiesOff, steps: [
        .openAppSettings,
        onAppPage,
        .switchOn(SetupLabels.liveActivities),
    ])

    /// The app's own page in Settings. Opening the settings link lands there on an iPhone; where it does not (the
    /// simulator shows the first page of Settings), the way there is walked.
    static let onAppPage = SetupStep.ensure(SetupLabels.keyboards + SetupLabels.liveActivities, wait: 3, otherwise: [
        .plan(.open(names: SetupLabels.settings)),
        .plan(.tap(labels: SetupLabels.apps)),
        .scrollToFind(SetupLabels.app, maxScrolls: 12),
        .plan(.tap(labels: SetupLabels.app)),
    ])
}
