# Firmware

作成日: 2026-12-13

**目的:** 最終の形（話しかけると iPhone が動くガジェット）のファームを置く。
- **M5Stack Stack-Chan（CoreS3）版:** 実機で動作中（2026-12-14 時点。`advpilot-fw/build-stackchan.sh`）。
  Muse ガジェット、カメラ、ウェイクワード、顔を押して話す操作、返事の日本語読み上げ（sanoTTS-jp）を含む。
- **Cardputer ADV 版:** ソースと設計メモだけで、実機には書き込んでいない。今 Cardputer で動いているのは
  試作ファーム（Manina BLE 入力専用 0.2.18）のまま。

| 場所 | 中身 |
|---|---|
| `advpilot-fw/` | Muse ガジェット ＋ iPhone 用の Bluetooth マウス・キーボード ＋ Adv Pilot アプリとの通信を 1 つにしたファーム（スタックチャン版は実機で動作中。返事の読み上げ `components/advpilot_tts/` を含む） |
| `musedive-hid/` | どの BLE 付き ESP32（S3・C3・C6・初代）でも動く、Bluetooth マウス・キーボード ＋ AdvLink だけのファーム（Muse は iPhone のアプリの中。Muse SDK・アバター・TTS なし）。2026-12-16 作成、ビルドのみ確認・実機未実行。[README](musedive-hid/README.ja.md) |

## 決まり

- Cardputer への書き込みは、持ち主のチャットでの OK を取ってからにする（今のファームとペアリングが置き換わる）。
- 書き込む前に、今の状態のフルバックアップを取り直す。手元の `Cardputer-Adv-Original-2026-12-11.bin` は
  出荷時のファームで、今動いている状態（ペアリング情報入り）ではない。
- Muse の SDK トークン（`mgst_…`）、Wi-Fi のパスワード、署名鍵はここに置かない。コミットもしない。
- ビルドしたファームを配ってよいのは `musedive-hid/` だけ（`musedive-hid/LICENSES/` を一緒に付ける）。
  `advpilot-fw/`（Muse・スタックチャン版）のファームと、本体のフラッシュのバックアップは配らない。
  理由は [THIRD_PARTY_NOTICES.md](../THIRD_PARTY_NOTICES.md) の「ファームのバイナリを配るかどうか」。
