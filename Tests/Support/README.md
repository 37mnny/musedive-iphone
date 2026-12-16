# Tests/Support

作成日: 2026-12-13

**目的:** 各テスト（`Tests/*Tests.swift`）が共通で使う道具。`Scripts/test.sh` が全テストに一緒にコンパイルする。

| ファイル | 中身 |
|---|---|
| `Check.swift` | `expect` / `expectEqual` / `finish`。失敗しても続け、1 回の実行で壊れた決まりを全部出す |
| `SimPhone.swift` | 実行エンジンのテスト用の「iPhone の模型」。ホーム画面・検索・設定などの画面、ポインタの動き、画面の読み取りの遅れや読み違いを、実機で測った値で再現する。`PilotHands` / `PilotEyes` / `PilotClock` として `PlanExecutor` につなぐ |
| `Catalog.swift` | アプリの文字列カタログ（`Sources/App/Localizable.xcstrings`）を読み、英語の元の文から日本語の表示を引く。テストはアプリの外で動くので `String(localized:)` は英語を返す。日本語の画面での決まり（小窓の字幕の見分け、終わりの知らせに使わない語）を確かめる時に使う |
| `SimSetup.swift` | 設定の自動化用の画面（ショートカット App の MuseDive のページと長押しメニュー、設定の MuseDive・キーボード・フルアクセスの確認、AssistiveTouch のシングルタップ一覧）。英語と日本語。スイッチは色付きで、つまみを押した時だけ切り替わる。フルアクセスの確認は、スイッチが先にオンに見える形や「許可」が読めない形にもできる |
| `SimSetup+Run.swift` | 設定の台本 1 つを模型の iPhone で回す道具（`setUp`）と、どの回でも守る決まり S1〜S3（押す所・押してはいけない物・最後の `reset`）。`SetupScriptTests` と `SetupGuardTests` が使う |
