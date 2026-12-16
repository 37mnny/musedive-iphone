# Sources/App

作成日: 2026-12-13

**目的:** 画面と、アプリ全体の進行。

| ファイル | 中身 |
|---|---|
| `PhoneController+Tap.swift` | ラベル・座標のタップと入力前のフォーカス、バナーに重なる文字の除外、ポインタ移動の計測 |
| `PhoneController+Capture.swift` | 画面 JPEG の取得と、同じフレームの文字読み取り・VM 転送の並行処理 |
| `PhoneController+Settle.swift` | 操作後の静止を待って画面を 1 回読み、文字・静止状態・画面の変化を返す |
| `AgentBubble+PictureInPicture.swift` | 小窓の再生・停止と表示状態を受け取る AVKit デリゲート。開始の失敗はエラーの種類と番号だけを記録 |
| `AgentBubble+Start.swift` | 小窓を出してよい時まで待つ: アプリが前面で 0.8 秒続くまで（手で共有した後はシステムのシートが残るため）。記録用のアプリ状態の略号 |
| `Theme.swift` | 配色、文字、余白、寸法と、共通の部品（押すと沈むキー InstrumentKey・LED・ActionRow・module・scrollBoundary） |
| `FaceView.swift` | MuseDisplay の共有時計と画像、ホーム・会話の表示帯、設定用の静止画と下端の予約領域 |
| `HomeStage.swift` | ホームの状態表示と操作 |
| `SetupWatcher.swift` | 許可・接続・ショートカット使用状況を確認。AssistiveTouch は iOS の状態とポインタの確認記録を併用。記録は AssistiveTouch の切り替えの通知で消し、ポインタが見えなかった時に外す |
| `SetupView.swift` | はじめの設定の6項目（ボード → AssistiveTouch → Muse → 許可 → 丸ボタン → キーボード）。自分での設定の実行中は、その進み具合だけを出す |
| `SelfSetupViews.swift` | 「MuseDive にまかせる」の説明・ボタン・前回の結果と手でする手順、実行中の画面（動くものを置かない。ショートカットのボタンは実行がこれを押すので、画面に 1 つだけ） |
| `SetupManualSteps.swift` | 設定の作業を手でする手順と作業名 |
| `PilotSession+Setup.swift` | 「MuseDive にまかせる」: 準備（ボード・共有・ポインタ）の後、1 回の実行の中で作業を順に行い、MuseDive に戻る。わざと MuseDive に戻っても止めない。作業ごとの結果を画面と IntentTrace（名前と番号だけ）に残す |
| `Localizable.xcstrings` | 文字列カタログ（元は英語、日本語訳つき）。画面・知らせ・ライブアクティビティ・Intent の題の文と、Core・Device の画面向けの文（Core のテストはカタログなしで動くので英語を返す）。Muse に送る文と記録用の文は英語のまま入れない |
| `InfoPlist.xcstrings` | `Config/Info.plist` の許可の説明（Bluetooth・マイク・画面の共有）の日本語訳 |
| `AppShortcuts.xcstrings` | 「話しかける」の App Shortcut の言い回しの日本語訳。最初の言い回し（Talk to / に話しかける）がショートカット App で作るショートカットの名前になり、自分での設定はその名前で探す（`SetupLabels.talkShortcutNames`。＋からアクションで作った時はインテントの題「Talk to Muse」/「Muse に話しかける」になり、それも探す） |
| `DetailsView.swift` | くわしく。状態・診断・待ち方・履歴 |
| `MuseLinkView.swift` | Muse の連携情報の取り込み・解除確認と、通話の利用可否の確認 |
| `PlanEditorView.swift` | 手順の入力・検査と実行 |
| `RecordRow.swift` | 実行履歴の1行 |
| `ScreenshotGallery.swift` | Debug ビルドで表示する撮影用の見本 |
| `SimulatorScreenFeed.swift` | ScreenCaptureKit がないシミュレータ専用（`ScreenFeed.swift` は `#if` でシミュレータから外す）。共有せず、画像も返さない |
| `Assets.xcassets` | アイコン・アクセント・起動色。カタログ内には README を置かない。アイコンは `Scripts/make-icon.swift` で作り直す（作り方はそのファイルの先頭） |
| `AdvPilotApp.swift` | 入口。起動時に通知デリゲートを登録。デバッグビルドだけの自動実行（実機テスト用） |
| `ShareLayout.swift` | 機種・OS ビルド・画面寸法と倍率・言語・文字サイズ・太字を取得し、手動許可後に得た位置を表示条件ごとに保存し、その位置で押して共有が始まらなければ消す。直接計測・組み込みの位置を優先。Debug の計測時は UI テストの 2 回の起動を UUID と表示条件で結び付ける |
| `PilotSession+ShareStartup.swift` | 共有停止中の丸ボタンで、調整・接続・シート遷移・登録位置を確認して一度だけ許可を押す。共有開始後は端末内で停止ボタンを読んでシートを閉じる。手動許可時は移動前後の異なるフレームで位置を照合する。元のアプリへは戻らず、MuseDive の画面のまま聞き取る |
| `PilotSession.swift` | 共有停止中の丸ボタンでは接続と必要なポインタ調整を共有確認より先に行う。位置合わせ・クリックテストの成功を AssistiveTouch がオンの証拠として残し、ポインタ非検出・クリック不達で取り消す。phone. 以外の Muse の呼び出し（状態確認を除く）は、直前の返答を「まだ作業中」として扱わせる。手動操作が必要な理由を会話画面とライブアクティビティに表示。待機中の HID 切断では共有を残し、入力は再接続まで止める。実行に進んだ Muse の `phone.*` の開始と結果を `WorkSignal` に渡す |
| `PilotSession+Pointer.swift` | ボードのマウスが画面に出ているか（AssistiveTouch がオフだとポインタが出ない）を、動かす前後の画面の変化で確かめる。判定できない場合は記録を変えず調整へ進む。ポインタ確認で見えなかった時だけ記録を外し、見えた記録は位置合わせ・クリックテスト・Muse の操作中の追跡で残す（iOS がオフと報告している時だけ） |
| `PointerCalibrator.swift` | 自分の画面に覆いを出し、クリックの着地点からポインタの動きを測る |
| `MainView.swift` | メイン画面。AssistiveTouch の状態変更時はポインタの記録を消す。画面の読み取り中は設定の反映を待つ。「準備して待機する」「アバターを出す」の開始前に通知許可の確認を待つ。操作結果のトースト（`FinishToast`）を会話画面より手前の上端に重ね、画面操作中・自動準備中・録音準備中・録音中は隠す |
| `ClickTestView.swift` | クリックテスト（赤い領域を押し、共有した画面でも赤→緑を確かめる） |
| `BridgeView.swift` | 連携サービスのペアリング画面 |
| `TestPadApp.swift` | 別のバンドル ID でビルドする開発用の的アプリ（`LAB_PAD` を付けた時だけ有効） |
| `TalkIntent.swift` | 準備中の自動入力だけ再押下を無視し、手動待ちの再押下は中止。「話しかける」を裏で開始し、共有または調整が必要な場合だけ前面へ移る。シーン生成前も同じ `PilotSession.shared` を使う。ライブアクティビティが開始できなければ録音しない |
| `TalkController.swift` | 準備から録音、送信、聞き取り結果の到着、読み上げまで。会話の終了時に操作結果の表示を引き継ぐ。送信中から思考中に移るときだけ受信音を鳴らす。聞き取り中の再押下で送信、それ以外は会話を止める。ショートカットからは、共有と調整が済んでいれば操作つきで待機を再開し、未準備なら共有確認から自動で準備する。別の画面から前面に移った場合はマイクを起動して最大 30 秒間待ち、バックグラウンドに移ったら聞き取りを開始する |
| `TalkController+Finish.swift` | 小窓の使用中は待機表示に戻す。丸ボタンの会話が正常に終わったら、操作結果を通知するか、直前に通知した結果を残す。失敗・中止時はすぐに閉じる |
| `TalkView.swift` | アプリ内の会話画面。顔・段階・説明・聞き取った文・返事と、下に固定した「やめる／今すぐ送る」「すべて止める」。説明は丸ボタン向けの文をこの画面のボタン名に言い換える |
| `TalkActivityAttributes.swift` | アプリとウィジェットで共有する会話の段階・表示文・音量などの型 |
| `TalkActivity.swift` | 「話しかける」のライブアクティビティ（見た目は `WidgetExtension/`）。結果の通知から 8 秒後に、会話が終わっていれば結果を残して閉じ、続いていれば会話表示に戻す。次の会話が始まれば予約を取り消す |
| `ShowAgentIntent.swift` | AssistiveTouch に割り当てられるショートカット「Muse のアバターを出す」。小窓の表示中は小窓の ⏸ と同じ操作、それ以外はアプリを開いて表示 |
| `IntentTrace.swift` | 開始時の共有状態・分岐・録音可否・返答有無、共有開始と停止、phone.type ごとの結果 1 行と失敗の要約（方式・数・理由コードと位置だけで、文字は入れない）、操作のまとまりの開始と結果の知らせ方（cue began / cue finish）、通知許可の結果の記録、Muse のコマンドが断られた・失敗した時の理由（cmd … failed why=…）。デバッグ版だけ（Caches/intent-trace.txt、直近 200 行、ミリ秒付き時刻とコマンド別の所要時間を含む）。プロセス終了時は停止行が残らない場合がある |
| `WorkSignal.swift` | 聞き取りと操作開始はシステム音。読み上げ中に結果を出した時は、表示だけ先に出し、音と VoiceOver は読み上げの後（最長 15 秒、次の操作が始まれば出さない）。前面では操作結果を画面上部に表示し、振動・音・VoiceOver で知らせる。背面ではライブアクティビティ、ローカル通知、システム音の順に一つを選ぶ。録音準備中・録音中は知らせない。ほかの画面操作中はバナーを出さず音だけ。操作終了と Muse の返答（最後の操作のあとの文は、通知・ライブアクティビティ・トーストの本文になる）を記録し、読み上げ中も待たずに無音で結果を示す。次の操作開始時は前の通知を消し、画面上部の表示や消せる通知の 0.6 秒、小窓の描画の 0.3 秒の長い方を並行コマンドも待つ。消せないライブアクティビティのバナーは上端が必要なコマンドだけが表示から 8 秒まで待つ。phone. 以外で画面を読む camera.capture も、画面上部の表示が消えるまで待つ |
| `FinishToast.swift` | 操作結果を 3 秒間（Muse の答えがある時は 6 秒、その言葉をオレンジのランプで）伝える上端のトーストの見た目（ランプ・字幕・説明）。トーストへのタップは受け止め、下に隠れたキーを押させない |
| `FinishNotifier.swift` | 前面での通知許可の確認、操作結果のローカル通知と消去。画面操作中の前面通知はリストだけに出す |
| `FinishSilent.wav` | ライブアクティビティの無音バナー用の 0.1 秒の無音 PCM |
| `AgentBubble.swift` | 浮かぶ Agent: ピクチャ・イン・ピクチャの小窓を常駐ボタンにする（ボタンはいつも ⏸。押すと話す・送る・止めるを順に。待機中も「再生中」と伝え、iOS の操作ボタンを顔の上に残さない）。準備の後、アプリが前面に落ち着いてから最新の絵を入れて出す。iOS が「出せる」と言うまで最長 5 秒待ち、断られたら一度だけやり直す。ポインタの作業中は絵を止める。表示中のみ描画し、操作中はオレンジのランプと「操作中」を固定し、終了後は結果を短く表示 |
| `AgentBubbleView.swift` | 浮かぶ Agent の元の絵を置くビュー（小窓はこの絵を写す。出している間は画面の右下に常に出す） |
| `MuseBridge.h` | Swift に静止画・動画の C API を公開 |
| `MuseStill.c` | アプリ、拡張、アイコン共通の静止画用描画器 |
| `MuseLive.c` | 動画専用の独立した描画器 |
| `AgentFacePainter.swift` | SDK の画素と色を変換し、状態別の静止画を保持 |
| `AgentPainter.swift` | 浮かぶ Agent の顔（`Sources/Core/AgentFace.swift`）を動画のコマに描く |
| `PhoneController.swift` | Muse の `phone.*` コマンドを受けて、ポインタ移動・タップ・スワイプ・画面の読み取りをする |
| `PhoneController+Return.swift` | 貼り付け前の復帰スワイプ、画面の再判定と復帰診断 |
| `PhoneController+Typing.swift` | `phone.type`: HID・ローマ字・MuseDive キーボード・貼り付けの各方式と、失敗時の理由（`TypingFailureNote`） |
| `PhoneController+PasteCheck.swift` | 貼り付け後の確認: 最大 2.5 秒、新しい画面を数回読み、許可ボタンが出たら一度押す。切り替え前と貼る直前に同じ文が何個あったかも数える。診断は数と距離だけ（`verify_*`） |

TestPad を手動ビルドする時は、白紙のアイコンを保つために `ASSETCATALOG_COMPILER_APPICON_NAME=` を渡します。
