# MuseDive HID ファーム

作成日: 2026-12-16。[English](README.md)

ふつうの Bluetooth（BLE）付き ESP32 基板を、MuseDive の iPhone アプリが動かす基板にするファームです。

- iPhone 用の **Bluetooth マウスとキーボード**（HID over GATT。AssistiveTouch と一緒に使う）
- アプリがポインタとキーの命令を送る **AdvLink** の通信
  （[docs/BOARD-PROTOCOL.md](../../docs/BOARD-PROTOCOL.md)）

Muse は iPhone の MuseDive アプリの中で動きます。このイメージには **Muse SDK・アバター・声（TTS）・カメラ・
Wi-Fi のコードは入っていません**。トークン・パスワード・鍵も持ちません。リンクマップに Muse SDK の実行部分・アバター・
TTS・`esp_new_jpeg` が出たり、Wi-Fi・IP・カメラのコードがイメージに少しでも入ったりすると、`build.sh` が失敗します。

**今の状態（2026-12-16）:** 下の 4 種類のチップで ESP-IDF v6.0.3 のビルドが通ります。**実機ではまだ動かしていません。**
`main`（f02f8c6）の MuseDive アプリは、まだ「MuseDive」という名前の基板を見つけられません。先に
`Sources/Device/AdvLink.swift` の基板の名前の判定を外すアプリの変更が要ります。

## 使えるチップ

| チップ | BOOT ボタン | 書き込みの USB | メモ |
|---|---|---|---|
| ESP32-S3 | GPIO0 | チップ内蔵の USB（`303a:1001`）。ドライバ不要 | 基準の基板は Seeed XIAO ESP32S3。専用イメージ（`xiao-esp32s3`、LED は GPIO21）あり。XIAO はアンテナを付ける |
| ESP32-C3 | GPIO9 | ほとんどの基板でチップ内蔵の USB | 安い「SuperMini」はアンテナが弱いことが多い |
| ESP32-C6 | GPIO9 | チップ内蔵の USB | イメージがいちばん大きい（Bluetooth の制御部をフラッシュから動かすため） |
| ESP32（初代） | GPIO0 | USB シリアル変換チップ（CP210x `10c4:ea60`、CH340 `1a86:7523`、CH9102 `1a86:55d4`、CH343 `1a86:55d3`、FTDI `0403:6001`/`6010`/`6015`）。Windows ではドライバが要ることがある | Bluetooth 4.2 で足りる。ブートローダーは 0x1000 |

ESP32-S2 と ESP32-P4 は Bluetooth LE が無いので使えません。イメージはチップごとに 1 つ（4 MB・DIO・PSRAM なし）で、
4・8・16 MB のモジュールで起動します。オクタルフラッシュのモジュールは対象外です。

## iPhone の登録

- **書き込んだらすぐに自分の iPhone とペアリングしてください。** 最初にボンディングして接続した iPhone が持ち主に
  なります。それまでは近くのどの iPhone でもなれてしまいます。
- 覚えておける iPhone は 4 台まで。5 台目は、いちばん古い 1 台と入れ替わります。
- マウス・キーボードと命令の通信を使えるのは登録済みの iPhone だけです。ほかの機器がつないでも何も返しません。
- 新しい iPhone を登録できない時（登録済みの iPhone があり、窓が閉じている）にボンディングした機器は、その場で
  ボンディングを消して切ります。登録済みの iPhone でない接続は、新しい iPhone を登録できる時を除き、30 秒で切ります。
  1 本しかない接続を、知らない機器が握り続けないためです。

### 2 台目以降の iPhone を足す

**登録の窓**を開いてから、新しい iPhone をペアリングします。1 回開くごとに 1 台だけ: 新しい iPhone が登録された時点、
または時間切れで窓は閉じます。開き方は 3 つです。

| 開き方 | 窓の長さ |
|---|---|
| **BOOT** を 3〜10 秒押してから離す | 60 秒 |
| 登録済みの iPhone の MuseDive から AdvLink の命令 `enroll.open [秒]` | 1〜120 秒（省略時 60） |
| USB のコンソールで `>enroll [秒]` | 1〜120 秒（省略時 60） |

基板は **Bluetooth の接続を同時に 1 本しか持ちません**。ペアリング済みの iPhone は自分からつなぎ直します。そのため、
どの開き方でも、先に登録済みの iPhone が基板を手放す（Bluetooth をオフにする、または 設定 → Bluetooth で
「接続解除」）と、新しい iPhone がつなげます。終わったら Bluetooth を元に戻してください。

### すべての iPhone を忘れさせる

**BOOT を 10〜20 秒押してから離します。** 基板はボンディング情報と登録済み iPhone の一覧を消して再起動します。そのあと
各 iPhone の 設定 → Bluetooth で「MuseDive」を削除（「このデバイスの登録を解除」）してから、ペアリングし直してください。
BOOT の 2 つの操作は、どちらも離した時（150 ms 離れたままの時）にだけ起きます。20 秒より長く Low のままのピン
（USB シリアル変換の DTR・ショート）や、電源を入れた時から Low のままのピンは、押したことになりません。

### LED

LED を指定したイメージ（今は `xiao-esp32s3`）だけ: ゆっくり点滅 = iPhone を待っている、点灯 = MuseDive アプリと
つながっている、速い点滅 = 登録の窓が開いている。

## コンソール

115200 baud。UART0 と、S3・C3・C6 ではチップ内蔵の USB でも使えます。`>` で始まる行だけが命令で、ほかはログです。
ブラウザの書き込みページは、書き込み後に `>version` で結果を確かめます。

| 送る行 | 返事 |
|---|---|
| `>version` | `@version 0.1.0`（CI のビルドは `@version 0.1.0+g<コミット>`） |
| `>enroll [秒]` | `@enroll open 60` |

## フラッシュの配置（固定）

`partitions_hid_4mb.csv`:

| 名前 | 場所 | 大きさ |
|---|---|---|
| ブートローダー | 0x0（初代 ESP32 は 0x1000） | |
| パーティション表 | 0x8000 | |
| factory（アプリ） | 0x10000 | 0x1F0000 |
| nvs（ボンディングと登録済み iPhone） | 0x200000 | 0x10000 |

NVS をアプリの**後ろ**に置いているので、0x0 から書く結合イメージでもそこまで届かず、更新してもペアリングは残ります。
**この配置は最初のリリースから固定です。** あとで NVS を動かすと、すべての基板ですべてのペアリングが消えます。

## ビルド

ESP-IDF v6.0.3 をシェルに読み込んだ状態で使います（`espressif/idf:v6.0.3` のコンテナと同じ）。ここにあるものは
どれも基板に書き込みません。

```sh
. "$IDF_PATH/export.sh"
./build.sh                 # esp32s3 esp32c3 esp32c6 esp32
./build.sh esp32c3         # チップを 1 つ
./build.sh xiao-esp32s3    # 基板用のイメージ（boards/）
./host-tests/run.sh        # 登録の決まりと状態の行を、パソコン上で確かめる
```

出力は `build-<名前>/` に入ります: `musedive-hid.bin`（アプリ、0x10000）、ブートローダー、パーティション表、
`musedive-hid.map`、大きさの表、`musedive-hid-<名前>-full.bin`（0x0 から書く結合イメージ）。

`build.sh` は毎回 `sdkconfig` を `sdkconfig.defaults*` と `boards/` から作り直すので、そこを変えれば必ず次の
イメージに入ります。`idf.py menuconfig` で変えた設定は残りません。設定はそれらのファイルに書いてください。

バージョンは `version.txt` にあります。`MUSEDIVE_COMMIT=<コミット>`（CI が付ける）があると、`build.sh` は `+g` と
コミットの先頭 7 桁を足すので、書き込みページは同じバージョンの別のビルドを見分けられます。ESP-IDF がイメージに入れ、
コンソールはそれを答えます。

2026-12-16 の計測（ESP-IDF v6.0.3、実機では未実行）:

| イメージ | アプリ | 結合イメージ | 静的 RAM の使用 / 残り |
|---|---|---|---|
| esp32s3 | 501,984 B | 567,520 B | DIRAM 90,919 B / 250,841 B |
| esp32c3 | 520,800 B | 586,336 B | DRAM 94,875 B / 226,421 B |
| esp32c6 | 660,480 B | 726,016 B | DIRAM 95,637 B / 356,475 B |
| esp32 | 487,312 B | 552,848 B | DRAM 27,787 B / 96,793 B、IRAM 94,127 B / 36,945 B |
| xiao-esp32s3 | 501,984 B | 567,520 B | esp32s3 と同じ |

## ファイル

| 場所 | 中身 |
|---|---|
| `build.sh` | 1 つまたは全部のイメージを作り、大きさを出し、結合イメージを作り、ライセンスの検査をする |
| `version.txt` | ファームのバージョン |
| `sdkconfig.defaults`、`sdkconfig.defaults.<チップ>` | 全チップ共通の設定 / チップごとの設定（基板の名前、BOOT のピン、USB のコンソール） |
| `boards/` | 基板用イメージ: チップの設定に重ねる設定（LED のピン） |
| `partitions_hid_4mb.csv` | 固定のフラッシュ配置 |
| `main/` | BLE のホスト、BOOT ボタンと LED、コンソール |
| `components/advp_core/` | マウス・キーボード・AdvLink: GATT の表、信頼と登録、命令の実行 |
| `host-tests/` | 純粋な部分のパソコン上のテスト |
| `LICENSES/` | ビルドしたイメージに付ける表記 |
| `web/` | ブラウザーで書き込むページのソース、そのテスト、取り込んだ ESP Web Tools |

`components/advp_core` は `../advpilot-fw/components/advpilot_bridge/advp_ble.c` と `advp_cmd.c`（スタックチャン /
Muse 版）のコピーから始めました。切り離した所はその README にあります。あとで 1 つの共通部品にまとめる予定です。
それまでは、片方を直したらもう片方も直してください。

## 書き込み用のページ

`web/` はブラウザーで書き込むページのソースです（ESP Web Tools と Web Serial。パソコンの Chrome か Edge）。
1 つのマニフェストで 4 チップに対応し、ESP Web Tools がつないだチップに合うビルドを選びます。ブートローダー・
パーティション表・アプリを別々に書き、結合イメージは使いません。そのため、使う人が「Erase device」に印を付けない
限り、0x200000 の NVS とペアリングはそのまま残ります。書き終わると、ページが基板に `>version` を聞いて確かめます。

```sh
./build.sh
python3 -I web/assemble_site.py site build-esp32s3 build-esp32c3 build-esp32c6 build-esp32
python3 -m http.server 8000 --bind 127.0.0.1 --directory site    # http://localhost:8000/
```

Web Serial は https か `localhost` でだけ動きます。`site/` は git に入れず、ここには公開する仕組みもありません。
くわしくは [web/README.md](web/README.md)。

## CI

[`.github/workflows/firmware.yml`](../../.github/workflows/firmware.yml) が、`espressif/idf:v6.0.3` のコンテナ
（ダイジェストで固定）で 4 つのイメージを作り、パソコン上のテストと書き込みページのテストを回し、書き込みページを
組み立てて、結果をワークフローの成果物として 14 日残します。公開リポの `main` に push すると、書き込みページを
GitHub Pages（<https://notef-neighbor.github.io/musedive-iphone/>）に出します。リリースは出しません。

## ライセンス

コードは Apache-2.0 です（リポジトリの `LICENSE` と `NOTICE`）。Muse Gadget SDK（Apache-2.0、Meta）を手本にした
ファイルは、先頭にそう書いています。HID のレポート記述子は TinyUSB のひな形（MIT）に合わせています。

ビルドしたイメージは [LICENSES/](LICENSES/README.md) を付ければ配れます。リンクされる物（ESP-IDF・NimBLE・
TinyCrypt・FreeRTOS・picolibc・TLSF・Xtensa HAL・TinyUSB）の表記を、リンクマップと照らして入れてあります。
書き込みページにも同じファイルを `licenses/` に入れます。`../advpilot-fw/` のスタックチャン / Muse 版は配りません
（[THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md)）。
