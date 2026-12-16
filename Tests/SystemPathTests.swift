func lastStep(_ place: SystemPath.Place, _ ja: Bool) -> String {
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
expect(SystemPath.text(.assistiveTouch, japanese: true).hasPrefix("設定 › アクセシビリティ › タッチ › "))
expect(SystemPath.text(.assistiveTouch, japanese: false).hasPrefix("Settings › Accessibility › Touch › "))
for ja in [true, false] {
    for place in SystemPath.Place.allCases {
        let path = SystemPath.text(place, japanese: ja)
        expect(path.hasPrefix(ja ? "設定 › " : "Settings › "))
        switch place {
        case .appMicrophone, .appLiveActivities, .appKeyboards:
            expect(path.contains(ja ? "アプリ › \(AppName.display) ›" : "Apps › \(AppName.display) ›"))
        case .singleTap, .dwell:
            expect(path.hasPrefix(SystemPath.text(.assistiveTouch, japanese: ja) + " › "))
        default: break
        }
        expect(path.hasSuffix(" › " + lastStep(place, ja)), "\(place) ends with \(lastStep(place, ja))")
        // A sentence may name the last step alone ("同じ画面の「滞留コントロール」"): the same word in the device's language.
        expectEqual(SystemPath.name(place, japanese: ja), lastStep(place, ja))
    }
    expectEqual(SystemPath.shareEntireScreen(japanese: ja), ja ? "画面全体を共有" : "Share Entire Screen")
}
finish("SystemPath")
