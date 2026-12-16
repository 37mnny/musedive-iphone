# API リファレンス: 連携サービス（Adv Pilot Bridge）とのやり取り

作成日: 2026-12-13

リモートのエージェントの指示を iPhone へ届ける中継サービスと、Adv Pilot（iPhone）の間の取り決めです。
**サービス本体の実装はこのリポジトリにありません。** ここに書くのは、アプリ（`Sources/Device/RelayBridge.swift`）が
前提にしている形です。サービス側を変える時は、この形を保つか、アプリも同じ変更で直してください。

- 接続先: ビルド設定 `ADVPILOT_BRIDGE_ORIGIN`。https か localhost だけを受け付けます。
- 入口のヘッダーの名前: ビルド設定 `ADVPILOT_BRIDGE_GATEWAY_HEADER`。
- どちらも git に入れない `Config/AdvPilot.local.xcconfig` に書きます（見本は `Config/AdvPilot.local.xcconfig.example`）。空なら連携しません。
- すべて `POST`、`Content-Type: application/json`、リダイレクトには従いません。
- 応答は 200 かつ 12,000 バイト未満だけを受け付けます。1 回の通信は最長 9 秒です。
- 送るのは下の表の値だけです。画面の画像・読み取った文字は送りません。

端末内のキーボード連携（`127.0.0.1:47821` の `/next`・`/ack`）と `phone.type` の結果は [KEYBOARD-BRIDGE.md](KEYBOARD-BRIDGE.md) に書いています。
アプリと基板の BLE のコマンド（AdvLink）は [BOARD-PROTOCOL.md](BOARD-PROTOCOL.md) にあります。
2026-12-16 の追加（互換）: 基板のコマンド `enroll.open [秒]`（登録済みの iPhone からだけ。新しい iPhone を登録する窓を
1〜120 秒、省略時 60 秒開き、`<番号> ok <秒>` を返す）。詳しくは BOARD-PROTOCOL.md の「iPhone の登録」。
同じ日の変更（`Firmware/musedive-hid` のファームだけ）: `move`・`flick` の DX・DY は ±4000 までになり、超えると
`<番号> err out of range (max 4000)` を返します（画面の高さは約 1100 なので、画面の中の移動には影響しません）。
2026-12-15 の破壊的な変更: `/ack` に `inserted` が加わり、`ok` は挿入を確認できた時だけ true になりました（省略は未確認）。
`phone.type` の HID・ローマ字入力の `committed` は常に false になり、指定値は `commit_requested` に移りました。

## 認証

| ヘッダ | 中身 | いつ |
|---|---|---|
| `<ADVPILOT_BRIDGE_GATEWAY_HEADER>: Bearer <接続キー>` | サービス自体へ入るための鍵 | 毎回 |
| `Authorization: Bearer <端末トークン>` | ペアリングで発行された、この iPhone 用の鍵 | `phone/next` と `phone/result` |

接続キーと端末トークンは iPhone のキーチェーン（この端末のみ・ロック解除中のみ）に保存します。

## `POST /phone/pair` — ペアリング

リクエスト

```json
{ "code": "<48 桁の 16 進数。サービス側で発行したワンタイムコード>" }
```

レスポンス

```json
{ "device_token": "<64 桁の 16 進数>" }
```

## `POST /phone/next` — 指示を取りに行く／待機を解く

アプリが「待機中」の間、1 秒おきに `armed: true` で呼びます。待機を終える時に `armed: false` で 1 回呼びます。

リクエスト

```json
{ "armed": true }
```

レスポンス（指示が無い時は `task` が `null`）

```json
{ "task": { "id": "t_123", "goal": "<指示>", "expires": 1797130000 } }
```

| 項目 | 意味 |
|---|---|
| `id` | 結果を返す時に使う番号 |
| `goal` | 指示。下の 2 通りだけを受け付ける |
| `expires` | 期限（UNIX 秒）。残りが 10 秒以下なら実行せず `blocked` を返す |

`goal` に書けるもの

1. 手順の文字（[AGENT-GUIDE.md](AGENT-GUIDE.md) の書式）。例:
   `ADVPILOT 1; OPEN Settings | 設定; TAP Battery | バッテリー; SEE Low Power Mode | 低電力モード; END`
2. 以前からの固定の文 `Show the Battery screen in iPhone Settings. Do not change settings.`
   （iPhone 側に持っている「バッテリー画面を開く」手順に置き換えて実行する）

それ以外の文字は実行せず、`blocked` を返します。

**build 7 での変更（互換）:** 1 の「手順の文字」を受け付けるようになりました。2 は今までどおり動きます。

## `POST /phone/result` — 結果を返す

リクエスト

```json
{ "id": "t_123", "state": "verified" }
```

`state` は `verified`（全手順を画面で確かめた）／`not_verified`（途中で確かめられず止めた）／
`blocked`（実行しなかった）のどれかです。

レスポンス

```json
{ "ok": true }
```
