import Foundation

enum SystemPath {
    enum Place: CaseIterable { case bluetooth, assistiveTouch, singleTap, dwell, appMicrophone, appLiveActivities, appKeyboards }
    static var japanese: Bool { Locale.preferredLanguages.first?.hasPrefix("ja") ?? true }

    static func text(_ place: Place, japanese ja: Bool = japanese) -> String {
        let settings = ja ? "設定 › " : "Settings › "
        let touch = settings + (ja ? "アクセシビリティ › タッチ › " : "Accessibility › Touch › ") + name(.assistiveTouch, japanese: ja)
        let app = settings + (ja ? "アプリ › " : "Apps › ") + AppName.display + " › "
        switch place {
        case .bluetooth: return settings + name(place, japanese: ja)
        case .assistiveTouch: return touch
        case .singleTap, .dwell: return touch + " › " + name(place, japanese: ja)
        case .appMicrophone, .appLiveActivities, .appKeyboards: return app + name(place, japanese: ja)
        }
    }

    /// The last step alone, as the Settings app labels it.
    static func name(_ place: Place, japanese ja: Bool = japanese) -> String {
        switch place {
        case .bluetooth: "Bluetooth"
        case .assistiveTouch: "AssistiveTouch"
        case .singleTap: ja ? "シングルタップ" : "Single-Tap"
        case .dwell: ja ? "滞留コントロール" : "Dwell Control"
        case .appMicrophone: ja ? "マイク" : "Microphone"
        case .appLiveActivities: ja ? "ライブアクティビティ" : "Live Activities"
        case .appKeyboards: ja ? "キーボード" : "Keyboards"
        }
    }

    static func shareEntireScreen(japanese: Bool = japanese) -> String {
        japanese ? "画面全体を共有" : "Share Entire Screen"
    }
}
