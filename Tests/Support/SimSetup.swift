import Foundation
import CoreGraphics

// The screens MuseDive's own setup goes through, for SimPhone: the app's page in Shortcuts (the talk tile, its
// long-press menu and the editor a new shortcut opens in), and in Settings the app's page with its Keyboards and
// Live Activities, the Full Access alert, and Accessibility > Touch > AssistiveTouch > Single-Tap with the Shortcuts
// library at the end of its list. As seen on the iOS 27.2 simulator in English and Japanese; positions are approximate.
//
//     let phone = SimPhone(showing: .app(.shortcuts))
//     phone.settings = .forSetup(.japanese); phone.shortcuts.texts = .japanese

struct SimColour: Equatable, Sendable {
    let red: UInt8, green: UInt8, blue: UInt8
    /// The track of a switch that is on, and of one that is off.
    static let switchGreen = SimColour(red: 52, green: 199, blue: 89)
    static let switchGrey = SimColour(red: 233, green: 233, blue: 235)
    init(red: UInt8, green: UInt8, blue: UInt8) { self.red = red; self.green = green; self.blue = blue }
    init(grey: UInt8) { self.init(red: grey, green: grey, blue: grey) }
}

extension SimScreen {
    /// The average colour of an area, from the patches over it (text is left out: it covers little of a switch).
    func colour(in rect: CGRect) -> ScreenColour {
        let samples = 8
        var sum = (red: 0.0, green: 0.0, blue: 0.0)
        for i in 0..<samples {
            for j in 0..<samples {
                let spot = CGPoint(x: rect.minX + rect.width * (Double(i) + 0.5) / Double(samples),
                                   y: rect.minY + rect.height * (Double(j) + 0.5) / Double(samples))
                let colour = patches.last { $0.box.contains(spot) }.map { $0.colour ?? SimColour(grey: $0.gray) } ?? SimColour(grey: backdrop)
                sum = (sum.red + Double(colour.red), sum.green + Double(colour.green), sum.blue + Double(colour.blue))
            }
        }
        let scale = 255.0 * Double(samples * samples)
        return ScreenColour(red: sum.red / scale, green: sum.green / scale, blue: sum.blue / scale)
    }
}

// MARK: Texts

struct SimSetupTexts: Sendable {
    var settings = "Settings", accessibility = "Accessibility", touch = "Touch", assistiveTouch = "AssistiveTouch"
    var on = "On", singleTap = "Single-Tap", openMenu = "Open Menu", customActions = "CUSTOM ACTIONS"
    var otherTouchRows = ["Customize Top Level Menu", "Double-Tap", "Long Press"]
    var actions = ["None", "Open Menu", "Notification Center", "Control Center", "Home", "App Switcher", "Lock Rotation",
                   "Lock Screen", "Volume Up", "Volume Down", "Shake", "Screenshot", "Analytics", "Speak Screen", "Siri",
                   "Spotlight", "Camera", "Pinch", "Double Tap", "Scroll", "Zoom", "Magnifier", "Classic Invert",
                   "Smart Invert", "Background Sounds", "Reachability", "Restart", "Hover Text"]
    var shortcutsSection = "SHORTCUTS"
    var apps = "Apps", keyboards = "Keyboards", liveActivities = "Live Activities", fullAccess = "Allow Full Access"
    var appRows = ["Siri", "Search", "Notifications"]
    var allow = "Allow", dontAllow = "Don’t Allow", alertTitle = ["Allow Full Access for “MuseDive”", "Keyboards?"]
    var talkTile = "Talk", talkShortcut = "Talk to MuseDive", myShortcuts = "My MuseDive Shortcuts"
    var newShortcut = "New Shortcut", addToHome = "Add to Home Screen", editorHint = "Search for apps and actions"

    static let english = SimSetupTexts()
    static let japanese: SimSetupTexts = {
        var t = SimSetupTexts()
        (t.settings, t.accessibility, t.touch, t.on) = ("設定", "アクセシビリティ", "タッチ", "オン")
        (t.singleTap, t.openMenu, t.customActions) = ("シングルタップ", "メニューを開く", "カスタムアクション")
        t.otherTouchRows = ["最上位メニューをカスタマイズ", "ダブルタップ", "長押し"]
        t.actions = ["なし", "メニューを開く", "通知センター", "コントロールセンター", "ホーム", "Appスイッチャー", "画面の向きをロック",
                     "画面をロック", "音量を上げる", "音量を下げる", "シェイク", "スクリーンショット", "解析", "画面の読み上げ", "Siri",
                     "Spotlight", "カメラ", "ピンチ", "ダブルタップ", "スクロール", "ズーム", "拡大鏡", "反転（クラシック）",
                     "反転（スマート）", "バックグラウンドサウンド", "簡易アクセス", "再起動"]
        t.shortcutsSection = "ショートカット"
        (t.apps, t.keyboards, t.liveActivities, t.fullAccess) = ("アプリ", "キーボード", "ライブアクティビティ", "フルアクセスを許可")
        t.appRows = ["Siri", "検索", "通知"]
        (t.allow, t.dontAllow) = ("許可", "許可しない")
        t.alertTitle = ["“MuseDive”キーボードへのフル", "アクセスを許可しますか?"]
        (t.talkTile, t.talkShortcut, t.myShortcuts) = ("話しかける", "MuseDiveに話しかける", "マイMuseDiveショートカット")
        (t.newShortcut, t.addToHome, t.editorHint) = ("新規ショートカット", "ホーム画面に追加", "アプリとアクションを検索")
        return t
    }()
}

// MARK: Settings

struct SimAlert: Equatable, Sendable {
    /// The switch that turns on when the alert is allowed.
    let switchName: String
    let title: [String]
    let allow: String, deny: String
    /// The switch slides on as the alert comes up, and the dimming lets its green through.
    var switchShowsOn = false
    /// What the reader makes of the allow button, when not its text.
    var allowReadAs: String?

    /// Over the whole page: a click outside the alert does nothing.
    func draw(on screen: inout SimScreen) {
        if !switchShowsOn { screen.patch(0, 0, 1, 1, gray: 120) }
        screen.target("outside the alert", 0, 0, 1, 1, .nothing)
        screen.patch(0.13, 0.38, 0.74, 0.22, gray: 235)
        for (index, line) in title.enumerated() {
            let width = 0.0205 * Double(line.count)
            screen.text(line, 0.5 - width / 2, 0.41 + 0.026 * Double(index), width, 0.02)
        }
        for (index, (label, allows)) in [(deny, false), (allow, true)].enumerated() {
            let left = 0.13 + 0.37 * Double(index), width = 0.0205 * Double(label.count)
            screen.text(allows ? allowReadAs ?? label : label, left + 0.185 - width / 2, 0.555, width, 0.02)
            screen.target(label, left, 0.53, 0.37, 0.07, .alertAnswer(allow: allows))
        }
    }
}

extension SimSettings {
    /// Settings with the pages of the setup, in English (on top of the stock pages) or in Japanese (alone).
    /// AssistiveTouch, Live Activities and Tap to Wake are on; the keyboard is not added yet.
    static func forSetup(_ t: SimSetupTexts) -> SimSettings {
        var settings = SimSettings()
        if t.settings != "Settings" {
            settings.path = [t.settings]
            settings.pages = [t.settings: SimPage(title: t.settings, largeTitle: true, rows: [
                ["機内モード", "Wi-Fi", "Bluetooth", "モバイル通信"], ["一般", t.accessibility, "カメラ", "コントロールセンター", "画面表示と明るさ"],
                ["通知", "サウンドと触覚", "集中モード", "スクリーンタイム"], [t.apps],
            ].flatMap { group in group.enumerated().map { SimRow(label: $0.element, gapBefore: $0.offset == 0) } })]
        }
        func page(_ title: String, back: String, icons: Bool = true, _ rows: [SimRow]) {
            settings.pages[title] = SimPage(title: title, icons: icons, rows: rows, backTitle: back)
        }
        page(t.accessibility, back: t.settings, [
            SimRow(label: "VoiceOver", gapBefore: true), SimRow(label: "Zoom"), SimRow(label: "Motion"),
            SimRow(label: t.touch, gapBefore: true), SimRow(label: "Switch Control"), SimRow(label: "Voice Control"),
        ])
        page(t.touch, back: t.accessibility, [
            SimRow(label: t.assistiveTouch, detail: t.on, gapBefore: true), SimRow(label: "Haptic Touch"),
            SimRow(label: "Tap to Wake", opens: false, gapBefore: true, switchOnly: true),
        ])
        page(t.assistiveTouch, back: t.touch, icons: false, [
            SimRow(label: t.assistiveTouch, opens: false, gapBefore: true, switchOnly: true),
            SimRow(label: t.otherTouchRows[0], gapBefore: true),
            SimRow(label: t.customActions, opens: false, gapBefore: true, header: true),
            SimRow(label: t.singleTap, detail: t.openMenu), SimRow(label: t.otherTouchRows[1], detail: t.actions[0]),
            SimRow(label: t.otherTouchRows[2], detail: t.actions[0]),
        ])
        settings.pages[t.singleTap] = SimPage(title: t.singleTap, icons: false,
            rows: t.actions.map { SimRow(label: $0, opens: false, picks: true) }
                + [SimRow(label: t.shortcutsSection, opens: false, gapBefore: true, header: true)],
            backTitle: t.assistiveTouch, listsLibrary: true)
        let apps = ["App Store", "Books", "Calendar", "Camera", "Clock", "Contacts", "FaceTime", "Files", "Maps", "Messages",
                    "Music", "MuseDive", "News", "Notes", "Photos", "Reminders", "Safari", "Shortcuts", "Weather"]
        page(t.apps, back: t.settings, apps.enumerated().map { SimRow(label: $0.element, gapBefore: $0.offset == 0) })
        page("MuseDive", back: t.apps, t.appRows.enumerated().map { SimRow(label: $0.element, gapBefore: $0.offset == 0) } + [
            SimRow(label: t.liveActivities, opens: false, switchOnly: true), SimRow(label: t.keyboards),
            SimRow(label: "Background App Refresh", opens: false, switchOnly: true),
        ])
        page(t.keyboards, back: "MuseDive", icons: false, [
            SimRow(label: "MuseDive", opens: false, gapBefore: true, switchOnly: true),
            SimRow(label: t.fullAccess, opens: false, switchOnly: true, shownWhenOn: "MuseDive"),
        ])
        settings.alerts[t.fullAccess] = SimAlert(switchName: t.fullAccess, title: t.alertTitle, allow: t.allow, deny: t.dontAllow)
        settings.switchedOn = [t.assistiveTouch, t.liveActivities, "Tap to Wake"]
        return settings
    }

    /// Where the app's settings link lands on an iPhone.
    static func appPage(_ t: SimSetupTexts) -> [String] { [t.settings, t.apps, "MuseDive"] }

    /// A section heading, a switch row, or a row to choose.
    func draw(_ row: SimRow, of page: SimPage, top: Double, on screen: inout SimScreen) {
        let textTop = top + 0.0208
        if row.header {
            screen.text(row.label, 0.082, textTop + 0.004, 0.017 * Double(row.label.count), 0.016)
            return
        }
        screen.patch(0.041, top, 0.918, Self.rowHeight, gray: 255)
        if page.icons { screen.patch(0.051, top + 0.011, 0.075, 0.039, gray: SimScreen.tint(row.label)) }
        screen.text(row.label, page.icons ? 0.164 : 0.082, textTop, 0.0205 * Double(row.label.count), 0.02)
        if row.picks {
            screen.target(row.label, 0.041, top, 0.918, Self.rowHeight, .pick(page.title, row.label))
            return
        }
        // A click on the row's text does nothing; the switch (51 x 31 pt) at its right end turns it.
        screen.target(row.label, 0.041, top, 0.918, Self.rowHeight, .nothing)
        let on = switchedOn.contains(row.label) || alert.map { $0.switchShowsOn && $0.switchName == row.label } == true
        screen.patch(0.83, top + 0.0125, 0.13, 0.037, gray: on ? 150 : 225, colour: on ? .switchGreen : .switchGrey)
        screen.patch(on ? 0.895 : 0.835, top + 0.0145, 0.06, 0.033, gray: 255)
        screen.target(row.label + " switch", 0.83, top + 0.0125, 0.13, 0.037, .flip(row.label))
    }

    mutating func press(_ effect: SimEffect) -> [SimSideEffect] {
        switch effect {
        case .flip(let name):
            if !switchedOn.contains(name), let ask = alerts[name] { alert = ask; return [] }
            switchedOn.formSymmetricDifference([name])
            return [.settingChanged(name)]
        case .alertAnswer(let allow):
            guard let asked = alert else { return [] }
            alert = nil
            guard allow else { return [] }
            switchedOn.insert(asked.switchName)
            return [.settingChanged(asked.switchName)]
        case .pick(let page, let value):
            picked[page] = value
            return [.settingChanged(page)]
        default:
            return []
        }
    }
}

// MARK: Shortcuts

/// The app's page in Shortcuts (Library > Apps > MuseDive), as ShortcutsLink opens it.
struct SimShortcuts: Sendable {
    var texts = SimSetupTexts.english
    var menuOpen = false
    /// A new shortcut opens in its editor, over the page.
    var editorOpen = false
    /// A long press on the tile's icon opens no menu.
    var menuFails = false

    /// The middle of the tile's title, and of its icon 44 pt above it.
    static let titleMidY = 0.31, iconMidY = 0.31 - 44 / 844

    func screen(library: [String]) -> SimScreen {
        var screen = SimScreen(backdrop: 242)
        if editorOpen {
            screen.title(library.last ?? texts.talkShortcut)
            screen.patch(0.05, 0.15, 0.9, 0.12, gray: 255)
            screen.text(texts.editorHint, 0.1, 0.2, 0.0205 * Double(texts.editorHint.count), 0.02)
            return screen
        }
        screen.text("MuseDive", 0.041, 0.092, 0.0385 * 8, 0.036)
        screen.patch(0.041, 0.2, 0.44, 0.16, gray: 120)
        screen.patch(0.09, Self.iconMidY - 0.02, 0.08, 0.04, gray: 230)
        screen.text(texts.talkTile, 0.08, Self.titleMidY - 0.01, 0.0205 * Double(texts.talkTile.count), 0.02)
        // Measured: a short tap anywhere on the tile runs the talk intent; only its icon offers the menu.
        screen.targets.append(SimTarget(label: "tile", box: CGRect(x: 0.041, y: 0.2, width: 0.44, height: 0.16), effect: .runTalk, hold: .nothing))
        screen.targets.append(SimTarget(label: "tile icon", box: CGRect(x: 0.07, y: Self.iconMidY - 0.03, width: 0.17, height: 0.06),
                                        effect: .runTalk, hold: menuFails ? .nothing : .openMenu))
        if !library.isEmpty {
            screen.text(texts.myShortcuts, 0.041, 0.4, 0.0205 * Double(texts.myShortcuts.count), 0.022)
            for (index, name) in library.enumerated() {
                let top = 0.44 + 0.1 * Double(index)
                screen.patch(0.041, top, 0.44, 0.08, gray: 100)
                screen.text(name, 0.07, top + 0.05, 0.0205 * Double(name.count), 0.02)
                screen.target(name, 0.041, top, 0.44, 0.08, .runTalk)
            }
        }
        if menuOpen {
            screen.target("outside the menu", 0, 0, 1, 1, .dismissMenu)
            screen.patch(0.05, 0.37, 0.6, 0.12, gray: 250)
            for (index, (item, effect)) in [(texts.newShortcut, SimEffect.newShortcut), (texts.addToHome, .addToHome)].enumerated() {
                let top = 0.37 + 0.06 * Double(index)
                screen.text(item, 0.09, top + 0.02, 0.0205 * Double(item.count), 0.02)
                screen.target(item, 0.05, top, 0.6, 0.06, effect)
            }
        }
        return screen
    }

    mutating func press(_ effect: SimEffect, library: inout [String]) -> [SimSideEffect] {
        switch effect {
        case .runTalk: return [.talkRan]
        case .openMenu: menuOpen = true
        case .dismissMenu: menuOpen = false; editorOpen = false
        case .newShortcut:
            menuOpen = false; editorOpen = true
            library.append(texts.talkShortcut)
            return [.shortcutCreated]
        case .addToHome:
            menuOpen = false
            return [.addedToHomeScreen]
        default: break
        }
        return []
    }
}
