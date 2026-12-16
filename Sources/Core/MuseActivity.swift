enum MuseActivity {
    static func verb(for command: String) -> String? {
        switch command {
        case "phone.screen", "camera.capture": "画面の確認"
        case "phone.tap": "タップ"
        case "phone.type": "文字入力"
        case "phone.swipe": "スワイプ"
        case "phone.open": "アプリを開く"
        case "phone.key": "キー入力"
        case "phone.home": "ホーム画面へ"
        case "phone.back": "ひとつ前へ"
        case "phone.run": "手順の実行"
        default: command.hasPrefix("phone.") ? "操作" : nil
        }
    }
}
