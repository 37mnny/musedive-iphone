import Foundation

for (command, verb, japanese) in [("screen", "Checking the screen", "画面の確認"), ("tap", "Tap", "タップ"), ("type", "Typing", "文字入力"),
                                  ("swipe", "Swipe", "スワイプ"), ("open", "Opening an app", "アプリを開く"),
                                  ("key", "Key press", "キー入力"), ("home", "To the Home Screen", "ホーム画面へ"),
                                  ("back", "Back one screen", "ひとつ前へ"), ("run", "Running steps", "手順の実行"),
                                  ("unknown", "Operating", "操作")] {
    let result = MuseActivity.verb(for: "phone." + command)
    expectEqual(result, verb)
    expectEqual(result.flatMap(Catalog.japanese), japanese)
    expect(result?.contains(".") == false)
}
expectEqual(MuseActivity.verb(for: "camera.capture"), MuseActivity.verb(for: "phone.screen"))
expectEqual(MuseActivity.verb(for: "device.health"), nil)
expectEqual(MuseActivity.verb(for: "device.status"), nil)
finish("MuseActivity")
