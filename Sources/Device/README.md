# Sources/Device

作成日: 2026-12-13

**目的:** 実機の機能に触れる層。Core の protocol（`PilotHands`・`PilotEyes`・`PilotClock`）を実物でかなえる。

| ファイル | 中身 |
|---|---|
| `AdvLink.swift` | Cardputer との BLE（接続、命令を 1 本ずつ送り応答を待つ）。HID 切断時は応答待ちを失敗で終え、再送しない |
| `ScreenFeed.swift` | 画面の取得（ScreenCaptureKit）と端末内での文字の読み取り。選択待ちとピッカーの有効状態を区別し、選択通知を受けた時点で共有許可の自動クリックを禁止。デバッグ時は共有停止の呼び出し元とストリームのエラー番号を記録。共有中のフレームから差分用の濃淡を取得。静止待ちとポインタ移動前の短い待ち。JPEG を先に渡し、必要な場合だけ文字を読み取る。フレーム時刻が一致する場合は直近の文字と濃淡を再利用 |
| `HostClock.swift` | 画面のフレームに付ける時刻と待ち（`PilotClock`）。シミュレータでも同じものを使う |
| `MuseBridge.swift` | Muse の VM との接続（Noise XX の WebSocket）、`link.register` での登録（Muse での名前は `displayName`）、`phone.*` の受け付けと結果、画面の画像のアップロード |
| `MuseBridge+CallProbe.swift` | 登録用とは別の Noise 接続で音声を送らず通話の開始を確認し、受付を試した後は必ず終了を要求 |
| `KeyboardBridgeServer.swift` | 待機中・実行中だけ iPhone の中の `127.0.0.1:47821` で待ち受け、MuseDive キーボードに入力する文字を渡す |
| `RelayBridge.swift` | 連携サービスとの通信とペアリング情報（キーチェーン）。取り決めは `docs/API-REFERENCE.md` |
| `MuseBridge+Voice.swift` / `VoiceIO.swift` | 「話しかける」: 声を Muse に送って返事を受け取る（`/chat/stream` と `/chat/subscribe`）、マイクの録音と返事の読み上げ。開始音（ほかのアプリの上ではバナーの音も）が声に混ざらないよう、録音開始から 0.4 秒（ほかのアプリの上では 0.8 秒）は聞き取らない。共有開始後のアプリ切り替え待ちではマイクを先に開き、録音開始まで入力を破棄する。録音開始に失敗したときはデバッグ版でエラー番号を記録。浮かぶ Agent の間はマイクを開いたままにする（ほかのアプリの上では録音を新しく始められないため） |
