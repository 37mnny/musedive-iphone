# 第三者のソフトウェアの表記

作成日: 2026-12-14

このリポジトリが元にしたコードと、ビルドの時に取ってくる物の一覧です。本体のライセンスは [LICENSE](LICENSE)（Apache-2.0）。

## リポジトリに入っている物

### Muse Gadget SDK（Meta Platforms, Inc.、Apache-2.0）

<https://github.com/facebookincubator/muse-gadget-sdk>（commit `6a1630e`）。
Copyright (c) Meta Platforms, Inc. and affiliates. ライセンスの本文は [LICENSE](LICENSE) と同じ Apache License 2.0。

| このリポジトリの場所 | 元にした物 |
|---|---|
| [ThirdParty/MusePixel/](ThirdParty/MusePixel/README.md) | `esp32/components/muse/` の `muse_pixel.h`、`muse_speaking.h`、`muse_state.h` の 3 ファイル（変更なし） |
| `Sources/Core/MusePairing.swift` | `linux/src/musegadget/` の `pairing.py`・`ble_framing.py`・`server_hosts.py`・`ble_setup.py`・`muse_api.py` を Swift に移植し、変更した |
| `Sources/Core/MuseNoise.swift` | `linux/src/musegadget/noise/` と `link_client.py` を Swift に移植し、変更した |
| `Sources/Device/MuseBridge.swift` | `linux/src/musegadget/muse_api.py`（VM の取得・トークンの更新）と `link_client.py` を Swift に移植し、変更した |
| `Scripts/muse-pair.swift` | `linux/src/musegadget/ble_setup.py` と、未マージの PR #702 の `linux/src/musegadget/data/ble_helper.swift`（commit `6a1630e` には無い）を元にし、変更した |
| `Tests/MuseProtocolTests.swift` | SDK のテストベクター（`link_pairing_v5.json`、`vm-select-v1.json`）を写した |
| `Firmware/advpilot-fw/partitions_muse.csv`、`partitions_muse_8mb.csv` | `esp32/` の同名ファイルの写し（元のヘッダーを残している） |
| `Firmware/advpilot-fw/partitions_muse_tts.csv` | `esp32/partitions_muse.csv` を変更した物（元のヘッダーと変更点の説明を残している） |
| `Firmware/advpilot-fw/patches/` | SDK の Apache-2.0 のファイル（`esp32/components/muse/` の一部）を変更するパッチ |
| `Firmware/advpilot-fw/components/advpilot_bridge/advp_ble.c` | GATT と HID のサービスの組み立てを `esp32/components/muse_gadget_ble/mg_hogp.c` に倣った |
| `Firmware/musedive-hid/components/advp_core/advp_ble.c`、`advp_gatt.c` | 上と同じく `esp32/components/muse_gadget_ble/mg_hogp.c` に倣った（advpilot-fw から切り出した物） |
| `Firmware/musedive-hid/main/musedive_host.c` | ペアリングのし直し（`BLE_GAP_EVENT_REPEAT_PAIRING`）の受け方を `esp32/components/muse_gadget_ble/mg_hogp.c` に倣った |
| `Firmware/musedive-hid/components/advp_core/advp_trust.c` | ペアリング情報の保存先がいっぱいの時の扱い（相手のアドレスの記録はあきらめてボンディングを残す所）を `esp32/components/muse_gadget_ble/mg_hogp.c` に倣った |
| `Firmware/musedive-hid/main/musedive_console.c` | 行の形式（`>word` / `@word 答え`）と USB-Serial-JTAG の始め方を `esp32/main/sdk_token_console.c` に倣った |
| `Firmware/musedive-hid/web/` の `index.html`・`page.js`・`flasher-core.js`・`flasher-hooks.js`・`version-read.js`・`i18n.js`・`strings.js`・`make_manifest.py`・`stamp_modules.py`・`vendor/fetch_esp_web_tools.py`・`tests/` の一部 | `web-flasher/` のファイルを写して変更した（`strings.js` は `i18n.js` から分けた物。元のヘッダーと変更点の 1 行を残している） |

### ESP32 iPhone Agent（Henry Yuan、MIT License）

<https://github.com/onehumanbeing/esp32-iphone-agent>（commit `5e47d3b`）。Based on ESP32 iPhone Agent by Henry Yuan.

| このリポジトリの場所 | 元にした物 |
|---|---|
| `Sources/Device/ScreenFeed.swift` | 画面共有の受け口の一部（`ios/IPhoneAgent/Video/ScreenCaptureFeed.swift`）を移植し、変更した |
| `Firmware/advpilot-fw/components/advpilot_bridge/advp_cmd.c` ほか | BLE HID ブリッジの通信の約束に合わせて作り直した（コードは写していない） |

```
MIT License

Copyright (c) 2026 Henry Yuan

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

### ESP Web Tools（ESPHome、Apache-2.0）と esptool のフラッシャースタブ（Espressif、GPL-2.0-or-later）

`Firmware/musedive-hid/web/vendor/esp-web-tools/` は npm の `esp-web-tools@10.4.0` の `dist/web/` を変更せずに入れた物
（取り方とハッシュは同じフォルダの `README.md` と `SOURCE.json`）。中の `stub_flasher_*.js` は
[esptool-legacy-flasher-stub](https://github.com/espressif/esptool-legacy-flasher-stub) のフラッシャースタブで、
書き込みの間だけ基板の RAM で動く（ファームには入らない）。esptool-js の README は esptool v4.6.1 の物と書いているが、
実際は違う。チップごとに同じ物が入っているリリース（ESP32・S3・C3・C6 などは v1.3.0）と、そのソースへのリンクは
同じフォルダの `THIRD_PARTY_LICENSES.md`（2026-12-16 にリリースの添付ファイルと照らした）。ライセンスの本文は同じフォルダの
`LICENSE`・`LICENSE-GPL-2.0`・`THIRD_PARTY_LICENSES.md`。

### TinyUSB（hathach、MIT License）

`Firmware/musedive-hid/components/advp_core/advp_gatt.c` と `Firmware/advpilot-fw/components/advpilot_bridge/` の
HID レポートの並び（マウス・キーボード・コンシューマー）は TinyUSB の `hid_device.h` の型に倣った。
本文は [Firmware/musedive-hid/LICENSES/TinyUSB-MIT.txt](Firmware/musedive-hid/LICENSES/TinyUSB-MIT.txt)。

## ビルドの時に取ってくる物（リポジトリには入っていない）

| 物 | ライセンス | 注意 |
|---|---|---|
| [sanoTTS-jp](https://github.com/ayutaz/sanoTTS-jp) v1.2.0（`Firmware/advpilot-fw/fetch-sanotts.sh`） | コードは MIT。漢字の読みに使う `csrc/openjtalk/` は修正 BSD（Nagoya Institute of Technology）。重みは `LICENSE-MODEL.md`。辞書（`k1-dict-*.bin`）は NAIST-JDIC / UniDic 由来の BSD（`NOTICE-dictionary.txt`） | このファームは漢字の読みを有効にしてビルドするので Open JTalk のコードが入る。ファームを人に配る時は `NOTICE.txt`（`LICENSE-MODEL.md` の (A)）・用途の禁止事項・`LICENSE-APACHE-2.0.txt`・`NOTICE-openjtalk.txt`・`NOTICE-dictionary.txt` を一緒に付ける |
| Muse Gadget SDK の `esp32/avatar/muse_pixel.c`（commit `6a1630e`、`Scripts/fetch-muse-pixel.sh`） | SDK の README の条件 | アプリの標準アバターの描画。変更せずに使う |
| ESP-IDF と `espressif/esp_new_jpeg` | Apache-2.0、ESPRESSIF MIT | `esp_new_jpeg` は Espressif の製品でだけ使える |
| ESP-IDF v6.0.3 の部品（`Firmware/musedive-hid/` のファーム） | Apache-2.0 と、NimBLE・TinyCrypt・FreeRTOS・picolibc・TLSF・Xtensa HAL の BSD・MIT などの条件 | ファームに入る物の一覧と本文は [Firmware/musedive-hid/LICENSES/](Firmware/musedive-hid/LICENSES/README.md) |
| Muse Gadget SDK のファーム一式（`build-stackchan.sh`） | Apache-2.0 と、SDK の README にある例外 | SDK の Jollybot アバターは Apache-2.0 の対象外 |

## ファームのバイナリを配るかどうか

- **`Firmware/musedive-hid/` のファーム（`.bin`）は配ってよい。** 中身はこのリポジトリのコードと ESP-IDF の部品だけで、
  どれも Apache-2.0・BSD・MIT などの、表記を付ければ配ってよい条件です。配る時は [Firmware/musedive-hid/LICENSES/](Firmware/musedive-hid/LICENSES/README.md)
  を一緒に付けます。`build.sh` は、アバター・sanoTTS・`esp_new_jpeg`・Muse SDK の実行部分がリンクされていないことを
  ビルドのたびに確かめ、入っていればビルドを失敗させます。書き込み用のページ（`Firmware/musedive-hid/web/`）を置く時は、
  ページに載せているライセンスの本文とソースへのリンクもそのまま置きます。
- **`Firmware/advpilot-fw/`（Muse・スタックチャン版）のファームは配りません。** 上の表の条件の違う物がまとめて入るためです。
  特に、SDK の Jollybot アバターは Apache-2.0 の対象外です。使う人が各自でソースからビルドしてください。
- **本体のフラッシュのバックアップは、どちらのファームでも配りません。** SDK トークン・Wi-Fi の資格情報・BLE の鍵が入ります。
