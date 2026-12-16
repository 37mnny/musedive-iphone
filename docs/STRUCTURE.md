# フォルダ構成

作成日: 2026-12-13

| 場所 | 中身 |
|---|---|
| `Sources/App/Assets.xcassets` | アイコンと色。カタログ内に README は置かない |
| `AdvPilot.xcodeproj` | Xcode のプロジェクト。`Sources/` をフォルダごと取り込むので、アプリ専用のファイルを足すときは編集不要 |
| `Config/` | `Info.plist`、画面収録の entitlement、接続先などのビルド設定（`AdvPilot.xcconfig`。本物の値は git に入れない `AdvPilot.local.xcconfig` に書く）、開発用の的アプリの `TestPad-Info.plist`、実機用の値の見本（`local.env.example`） |
| `ThirdParty/` | 外部ソースと出典 |
| `ThirdParty/MusePixel/` | Muse の標準アバターの描画のヘッダー。描画本体の `muse_pixel.c` はビルド前に `Scripts/fetch-muse-pixel.sh` が SDK から取る |
| `Scripts/MuseSmoke.swift` / `Tests/MusePoseTests.swift` | 描画と OCR の検査 / ポーズと時計の検査 |
| `Sources/Core/` | 画面にも Bluetooth にも依存しない判定ロジック。Mac 上でテストできる |
| `KeyboardExtension/` | MuseDive キーボード拡張（ターゲット名は AgentFlickKeyboard）（表示中に `/next` で依頼を受け、挿入と確認をして `/ack` を返す）。拡張と共有する Core のファイルは、pbxproj の AgentFlickKeyboard ターゲットと `Scripts/test.sh` の両方に足す |
| `Sources/Device/` | ESP32 ボード（MuseDive のファーム。名前は問わず AdvLink のサービスで探す）との BLE、画面の取得と読み取り（文字・色）、連携サービスとの通信 |
| `Sources/App/` | 画面（SwiftUI）と、準備・待機・実行・自分での設定をまとめる `PilotSession`。画面の文は英語を元にし、日本語訳を `Localizable.xcstrings`（許可の説明は `InfoPlist.xcstrings`、ショートカットの言い回しは `AppShortcuts.xcstrings`）に置く。拡張は別のバンドルなので `WidgetExtension/`・`KeyboardExtension/` にもそれぞれ置く。全部の文に日本語があるかは `Scripts/check-project.py` が確かめる |
| `WidgetExtension/` | 「話しかける」をほかのアプリの上で使った時のライブアクティビティ（ウィジェット拡張） |
| `Tests/` | `Sources/Core` の単体テスト（1 ファイル = 1 実行ファイル）。`Tests/Support/` は共通の道具 |
| `Automation/` | 実機の自動テスト（XCUITest）。プロジェクトは XcodeGen の `project.yml` から作る |
| `Scripts/` | `test.sh`（Mac 上のテスト）、`device.sh`（実機のビルド・インストール・自動テスト）、`device-suite.sh`（実機テストをまとめて回す）、`check-project.py`、`fetch-muse-pixel.sh`（標準アバターの描画本体を SDK から取る）、`make-icon.swift`（MuseStill.c で標準アバターの静止画からアイコン 3 種を作り、Vision で文字が読めないか確かめる）、`sim-shots.sh`（シミュレータで見本を撮り build/shots に保存）、`muse-pair.sh`／`muse-pair.swift`（Muse との連携情報を作る） |
| `docs/` | 仕様と手引き（AI 向けの手順の書き方、基板との通信、連携サービスとのやり取り、端末内のキーボード連携） |
| `Firmware/` | Cardputer 用の Muse 統合ファームの骨組みと設計メモ（未書き込み・未検証。書き込みは持ち主の OK の後） |
| `Firmware/advpilot-fw/patches/` | Muse Gadget SDK に当てる小さな変更（スタックチャンの顔全体を話すボタンにする、など）。`build-stackchan.sh` が自動で当てる |
| `Firmware/advpilot-fw/components/advpilot_tts/` | Muse の返事（文字）をスタックチャンの中で日本語の声にする（sanoTTS-jp。`fetch-sanotts.sh` で取得、重みは git に入れない） |
| `Firmware/musedive-hid/` | どの BLE 付き ESP32（S3・C3・C6・初代）でも動く MuseDive 用ファーム（Bluetooth マウス・キーボード ＋ AdvLink だけ。Muse SDK・アバター・TTS なし）。`build.sh` で 4 チップをビルド |
| `Firmware/musedive-hid/main/` | musedive-hid の基板まわり: 起動、BLE のホスト、BOOT ボタンと LED、USB・UART のコンソール（`>version`・`>enroll`） |
| `Firmware/musedive-hid/boards/` | 特定の基板用の設定（チップの設定に重ねる。今は XIAO ESP32S3 の LED） |
| `Firmware/musedive-hid/host-tests/` | musedive-hid の純粋な部分（登録の決まり・ボンディングの空けかた・状態の行）をパソコンの C コンパイラで確かめるテスト |
| `Firmware/musedive-hid/components/` | musedive-hid の、基板に依存しない ESP-IDF の部品 |
| `Firmware/musedive-hid/components/advp_core/` | advpilot-fw から切り出した HID と AdvLink（GATT の表、登録とボンディングの管理、状態、命令の実行） |
| `Firmware/musedive-hid/components/advp_core/include/` | advp_core の公開ヘッダー（API、登録の決まり、状態の JSON） |
| `Firmware/musedive-hid/LICENSES/` | musedive-hid のファームを配る時に付ける表記（Apache-2.0・NOTICE と、リンクされる ESP-IDF の部品・TinyUSB のライセンス。リンクマップと照らした一覧は中の README） |
| `Firmware/musedive-hid/web/` | musedive-hid をブラウザーで書き込むページのソース（ESP Web Tools。1 つのマニフェストで 4 チップ、ブートローダー・パーティション表・アプリを別々に書くので、Erase に印を付けない限り NVS は消えない）。`assemble_site.py` で git に入れない `site/` を組み立てる。公開の仕組みは無い |
| `Firmware/musedive-hid/web/vendor/` | 書き込みページが自分のサイトから出す第三者のコード（取得スクリプト付き） |
| `Firmware/musedive-hid/web/vendor/esp-web-tools/` | ESP Web Tools 10.4.0 の配布物をそのまま（ハッシュ・ライセンス・フラッシャースタブのソースの場所付き） |
| `Firmware/musedive-hid/web/tests/` | 書き込みページのテスト（Node の `node --test` と Python の unittest。ブラウザーも基板も使わない） |
| `.github/` | GitHub の設定（今は CI だけ） |
| `.github/workflows/` | CI。`firmware.yml` は musedive-hid の 4 チップのビルドとテストと書き込みページの組み立てだけ（リリース・Pages の公開はしない） |
| `README.md` / `HANDOFF.md` | 使い方 / 開発の引き継ぎ |
| `LICENSE` / `NOTICE` / `THIRD_PARTY_NOTICES.md` | ライセンス（Apache-2.0 の原文）/ 著作権と元にしたコードの表記 / 第三者のソフトウェアの一覧と MIT の全文 |
| `SECURITY.md` | 脆弱性の報告の窓口と既知のリスク |
