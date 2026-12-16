for (command, verb) in ["screen":"画面の確認", "tap":"タップ", "type":"文字入力", "swipe":"スワイプ",
                        "open":"アプリを開く", "key":"キー入力", "home":"ホーム画面へ", "back":"ひとつ前へ",
                        "run":"手順の実行", "unknown":"操作"] {
    let result = MuseActivity.verb(for: "phone." + command)
    expectEqual(result, verb)
    expect(result?.contains(".") == false)
}
expectEqual(MuseActivity.verb(for: "camera.capture"), MuseActivity.verb(for: "phone.screen"))
expectEqual(MuseActivity.verb(for: "device.health"), nil)
expectEqual(MuseActivity.verb(for: "device.status"), nil)
finish("MuseActivity")
