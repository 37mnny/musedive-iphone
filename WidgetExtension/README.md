# WidgetExtension

作成日: 2026-12-14

「話しかける」の状態をロック画面と Dynamic Island に表示します。音声や返事の本文は表示しません。

- ホームやほかのアプリでは「話してください」の時と、会話ができなかった時だけバナーを要求します。そのあとの状態は Muse が画面を操作する邪魔にならないよう、バナーを出しません。音量更新で通知音は鳴りません。
- 帯と Dynamic Island は `MuseStill.c` と `AgentFacePainter.swift` で状態別の静止画を描く。状態ランプと音量計には基板のアクセント色を使う。
- Dynamic Island の小さい表示は顔と短い案内、最小表示は顔のみです。長押しで展開すると、状態と再押下の案内が読めます。
- 聞き取り中は 4 本のバーで音量を表示します。更新は最大で毎秒 1 回で、iOS が間引く場合があります。

| ファイル | 中身 |
|---|---|
| `TalkActivityWidget.swift` | ライブアクティビティの見た目。状態の型は `Sources/App/TalkActivityAttributes.swift` をアプリと共有 |
| `Info.plist` | ウィジェット拡張（`com.apple.widgetkit-extension`）としての設定 |
| `Localizable.xcstrings` | この拡張の文の日本語訳（元は英語）。一緒にビルドする `Sources/Core/AgentFace.swift` の字幕も入れる |
