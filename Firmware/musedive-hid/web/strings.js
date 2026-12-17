// Copyright (c) Meta Platforms, Inc. and affiliates.
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.
//
// Modified for MuseDive HID: the strings tables split out of i18n.js and rewritten for this installer.

// The installer page's text, in English (the default) and Japanese.
//
// index.html marks each piece of text with data-i18n="key" (plain text),
// data-i18n-rich="key" (**bold** and `code`) or data-i18n-label="key" (its
// aria-label); the scripts call t(key, params). "{name}" is a parameter.
// Everything is set as text, never as HTML.

export const STRINGS = Object.freeze({
  en: Object.freeze({
    "page.title": "MuseDive for iPhone",
    "hero.play": "Play concept demo",
    "hero.install": "Board setup",
    "hero.demo": "Concept demo · 48 seconds · Rendered animation",
    "hero.head": "One tap.",
    "hero.ask": "Then just ask.",
    "hero.copy": "Tap AssistiveTouch. Muse appears at the top of your screen, ready to listen. Tell it what you need and watch the cursor take it from there.",
    "hero.photo": "“Find that latte photo.”",
    "hero.send": "“AirDrop it to my Mac.”",
    "hero.detail": "Muse opens Photos and finds the shot. With your next few words, it opens the share sheet and picks your Mac.",
    "hero.ride": "“Get me a ride home.”",
    "hero.rideText": "From the Home Screen to a choice of rides. Follow Muse to the map and compare fares.",
    "hero.chat": "“Tell them I’m on my way.”",
    "hero.chatText": "Muse opens Messages, finds the conversation and sends your reply.",
    "hero.watch": "Play this scene",
    "hero.try": "Try MuseDive.",
    "hero.concept": "Scenes from the concept film",
    "hero.needs": "You’ll need an iPhone running iOS 27 or later, a Muse account, a Bluetooth ESP32 board and a Mac for setup. Voice requires Muse calling access.",
    "hero.start": "Get started on GitHub",
    "hero.flash": "Install firmware ↓",
    "hero.board": "Set up your board",
    "page.lede": "Turn an ESP32 board with Bluetooth into the mouse and keyboard the MuseDive iPhone app drives. Install it from Chrome or Edge on a desktop computer.",
    "lang.label": "Language",

    "before.heading": "Before you start",
    "before.browser": "Use **Chrome** or **Edge** on a desktop computer (Windows, macOS, Linux or ChromeOS). Safari, Firefox, iPhone, iPad and Android can't install firmware.",
    "before.chips": "Works on the ESP32-S3, ESP32-C3, ESP32-C6 and the original ESP32; the installer finds the chip by itself. The ESP32-S2 and ESP32-P4 have no Bluetooth LE and can't be used.",
    "before.cable": "Use a USB **data** cable plugged straight into the computer, not through a hub. A charge-only cable shows no port.",
    "before.monitors": "Close the Arduino IDE, `idf.py monitor` and any other serial monitor: only one program can use the port at a time.",
    "before.driver": "Original ESP32 boards connect through a USB-serial chip (CP210x, CH340, CH9102, CH343 or FTDI). On Windows it may need its driver before a port appears.",
    "before.xiao": "**Seeed XIAO ESP32S3:** attach the antenna that came with it first. Without it, Bluetooth barely reaches.",
    "before.replace": "Installing replaces whatever is on the board.",

    "install.heading": "Install",
    "install.allPorts": "Show all serial ports, not just the USB devices ESP32 boards use",
    "install.button": "Connect & install",
    "install.unsupported": "Your browser doesn't support Web Serial. Use Chrome or Edge on a desktop computer.",
    "install.notAllowed": "Web Serial needs a secure (https) connection.",
    "install.erase": "**First install:** tick **Erase device** when the installer asks. It removes the old firmware and anything it kept. **Updates:** leave it unticked, so your iPhone pairings are kept.",
    "install.boot": "No port appears? First tick **Show all serial ports** above: your board may use another USB chip. Still none, or the installer can't connect? Unplug the board, hold its **BOOT** button while you plug it back in, let go, then press Connect & install again.",
    "install.note": "Keep this tab in front while installing. Once the firmware is written, the page reads the version back from the board and says Done.",
    "install.dialogLanguage": "",
    "install.version": "This page installs MuseDive HID {version}.",
    "install.noManifest": "This page couldn't load the firmware, so it can't install it. Reload the page to try again.",
    "install.written": "Written. Checking the version on the board…",
    "install.checking": "Checking the version on the board…",
    "install.noVersion": "The firmware is written, but the board didn't report its version, so this can't confirm the update. Unplug the board, plug it back in, then use Check version below.",
    "install.wrongVersion": "The update didn't take: the board reports {version}, not {expected}. Install again.",
    "install.wrongVersionUnknown": "The update didn't take: the board reports {version}, not this page's version. Install again.",
    "install.done": "Done. The board runs MuseDive HID {version}. Now pair your iPhone (below).",

    "stop.cancelled": "Nothing was installed; your board still runs {version}.",
    "stop.cancelledUnknown": "Nothing was installed; your board still runs the firmware it had.",
    "stop.failed": "The install stopped before it finished. Nothing was installed; your board still runs {version}.",
    "stop.failedUnknown": "The install stopped before it finished. Nothing was installed; your board still runs the firmware it had.",
    "stop.erased": "The install stopped before it finished: the board was erased and nothing new was installed, so it won't start until you install again.",
    "stop.partial": "The install stopped before it finished: the new firmware is only partly written, so the board may not start. Keep it plugged in and install again.",
    "transfer.noTouch": "Don't unplug or touch the board until this says Done.",

    "log.save": "Save log",
    "log.note": "Something went wrong? Save this page's log and attach it to your report.",

    "after.heading": "After installing",
    "after.pairNow": "**Pair your iPhone right away.** The first iPhone that pairs becomes the board's owner; until then any iPhone nearby could.",
    "after.pair": "Power the board from any USB port or charger. On the iPhone, open MuseDive: it finds the board named **MuseDive**, and iOS asks to pair. Accept.",
    "after.assistive": "Turn on **AssistiveTouch** on the iPhone (Settings > Accessibility > Touch > AssistiveTouch), so the board can move the pointer.",
    "after.addPhone": "**Add another iPhone:** the board keeps one Bluetooth connection at a time, so first turn Bluetooth off on the paired iPhones (or Disconnect MuseDive in Settings > Bluetooth). Then hold **BOOT** for 3 seconds, let go, and pair the new iPhone within a minute. Turn Bluetooth back on afterwards. Opening the window from the MuseDive app needs the same: that iPhone lets go of the board first.",
    "after.forget": "**Forget every iPhone:** hold **BOOT** for 10 to 20 seconds, then let go. The board restarts; then remove MuseDive in Settings > Bluetooth on each iPhone and pair again.",

    "check.summary": "Already installed? Check the version",
    "check.note": "For a board running firmware from this page. Pick its port when asked.",
    "check.button": "Check version",
    "version.asking": "Asking the board for its version…",
    "version.none": "The board didn't report its version. Check it runs firmware from this page and that you picked its port.",
    "version.current": "This board runs {version}, the version this page installs.",
    "version.other": "This board runs {version}. This page installs {expected}.",
    "version.writeTimeout": "The serial write stalled. Unplug the board to release the port, then plug it back in and retry.",

    "flash.tooSmall": "This firmware needs {needed} MB of flash, but this board has {size} MB. Nothing was changed on it.",
    "flash.noMinimum": "The installer doesn't know how much flash this firmware needs, so nothing was changed on the board. Reload the page and install again.",
    "flash.notErased": "The installer couldn't check this board's flash before erasing it, so it erased and wrote nothing. Unplug the board, plug it back in and install again.",

    "licences.heading": "Licences and source",
    "licences.firmware": "The firmware is open source under the Apache License 2.0 and includes parts under MIT and BSD terms. These notices go with it:",
    "licences.page": "This page uses ESP Web Tools (Apache-2.0) and the packages it bundles. While installing, it loads esptool's flasher stub into the board's memory; the stub is licensed under GPL-2.0-or-later, and its source is at:",
    "licences.privacy": "No account and no token: the page talks only to the board over USB and sends nothing anywhere.",
    "footer.source": "Firmware source:",
  }),
  ja: Object.freeze({
    "page.title": "MuseDive で iPhone を操作",
    "hero.play": "コンセプトデモを再生",
    "hero.install": "ボード設定",
    "hero.demo": "コンセプトデモ · 48秒 · CGによる操作イメージ",
    "hero.head": "タップは一度。",
    "hero.ask": "あとは、声で。",
    "hero.copy": "AssistiveTouchを押すと、画面の上にMuseが登場。やりたいことを話したら、あとはカーソルの動きに注目。",
    "hero.photo": "「あのラテの写真、探して」",
    "hero.send": "「MacにAirDropして」",
    "hero.detail": "Museが写真アプリを開いて、あの一枚を見つけます。続けて頼めば、共有メニューからあなたのMacを選んで送信。",
    "hero.ride": "「家までタクシーを呼んで」",
    "hero.rideText": "ホーム画面から配車アプリへ。Museが地図を開き、車種と料金が並ぶ画面まで進みます。",
    "hero.chat": "「今向かってるって伝えて」",
    "hero.chatText": "Museがメッセージを開き、相手とのやりとりを見つけて、あなたの言葉を届けます。",
    "hero.watch": "このシーンを見る",
    "hero.try": "MuseDiveを試す。",
    "hero.concept": "コンセプト映像より",
    "hero.needs": "iOS 27以降のiPhone、Museアカウント、Bluetooth対応ESP32ボード、初期設定用のMacが必要です。音声操作にはMuseの通話機能が必要です。",
    "hero.start": "GitHubで始める",
    "hero.flash": "ファームウェアを書き込む ↓",
    "hero.board": "ボードをセットアップ",
    "page.lede": "Bluetooth 付きの ESP32 基板を、MuseDive の iPhone アプリが動かすマウスとキーボードにします。パソコンの Chrome か Edge からインストールします。",
    "lang.label": "表示言語",

    "before.heading": "はじめる前に",
    "before.browser": "パソコン（Windows、macOS、Linux、ChromeOS）の **Chrome** か **Edge** を使ってください。Safari、Firefox、iPhone、iPad、Android ではファームウェアをインストールできません。",
    "before.chips": "ESP32-S3、ESP32-C3、ESP32-C6、初代 ESP32 で動きます。チップの種類はインストーラーが自動で調べます。ESP32-S2 と ESP32-P4 は Bluetooth LE が無いので使えません。",
    "before.cable": "USB の**データ通信用**ケーブルで、ハブを通さずパソコンに直接つないでください。充電専用のケーブルではポートが出てきません。",
    "before.monitors": "Arduino IDE、`idf.py monitor` など、シリアルモニターは閉じてください。ポートは同時に 1 つのプログラムしか使えません。",
    "before.driver": "初代 ESP32 の基板は USB シリアル変換チップ（CP210x、CH340、CH9102、CH343、FTDI）でつながります。Windows では、ポートが出てくる前にそのドライバーが必要なことがあります。",
    "before.xiao": "**Seeed XIAO ESP32S3:** 付属のアンテナを先に取り付けてください。付けないと Bluetooth がほとんど届きません。",
    "before.replace": "インストールすると、基板に入っていたものは置き換わります。",

    "install.heading": "インストール",
    "install.allPorts": "ESP32 基板の USB デバイスだけでなく、すべてのシリアルポートを表示する",
    "install.button": "接続してインストール",
    "install.unsupported": "お使いのブラウザは Web Serial に対応していません。パソコンの Chrome か Edge を使ってください。",
    "install.notAllowed": "Web Serial には安全な接続（https）が必要です。",
    "install.erase": "**はじめてのインストール:** インストーラーに聞かれたら **Erase device** にチェックを入れてください。前のファームウェアと、それが保存していたものを消します。**更新:** チェックを入れないでください。iPhone とのペアリングがそのまま残ります。",
    "install.boot": "ポートが出てこないときは、まず上の **すべてのシリアルポートを表示** にチェックを入れてください。基板が別の USB チップを使っていることがあります。それでも出てこない、またはインストーラーが接続できないときは、基板を抜き、**BOOT** ボタンを押したまま挿し直してから離し、もう一度「接続してインストール」を押してください。",
    "install.note": "インストール中はこのタブを前面に表示したままにしてください。書き込みが終わると、このページが基板のバージョンを読み戻して「完了」と表示します。",
    "install.dialogLanguage": "インストーラーのウィンドウは英語で表示されます。",
    "install.version": "このページは MuseDive HID {version} をインストールします。",
    "install.noManifest": "ファームウェアを読み込めなかったため、インストールできません。ページを再読み込みして、もう一度お試しください。",
    "install.written": "書き込みが終わりました。基板のバージョンを確認しています…",
    "install.checking": "基板のバージョンを確認しています…",
    "install.noVersion": "ファームウェアは書き込まれましたが、基板からバージョンの応答がなかったため、更新を確認できません。基板を抜き差ししてから、下の「バージョンを確認」を使ってください。",
    "install.wrongVersion": "更新が反映されていません。基板のバージョンは {version} で、{expected} ではありません。もう一度インストールしてください。",
    "install.wrongVersionUnknown": "更新が反映されていません。基板のバージョン {version} は、このページのバージョンと一致しません。もう一度インストールしてください。",
    "install.done": "完了しました。基板は MuseDive HID {version} で動いています。続けて iPhone をペアリングしてください（下へ）。",

    "stop.cancelled": "何もインストールされていません。基板は引き続き {version} で動いています。",
    "stop.cancelledUnknown": "何もインストールされていません。基板は引き続き以前のファームウェアで動いています。",
    "stop.failed": "インストールが途中で止まりました。何もインストールされていません。基板は引き続き {version} で動いています。",
    "stop.failedUnknown": "インストールが途中で止まりました。何もインストールされていません。基板は引き続き以前のファームウェアで動いています。",
    "stop.erased": "インストールが途中で止まりました。基板は消去されましたが、新しいファームウェアは入っていないため、もう一度インストールするまで起動しません。",
    "stop.partial": "インストールが途中で止まりました。新しいファームウェアは一部しか書き込まれていないため、基板が起動しない可能性があります。挿したまま、もう一度インストールしてください。",
    "transfer.noTouch": "「完了」と表示されるまで、基板を抜いたり触ったりしないでください。",

    "log.save": "ログを保存",
    "log.note": "うまくいかないときは、このページのログを保存して報告に添付してください。",

    "after.heading": "インストールのあと",
    "after.pairNow": "**すぐに iPhone をペアリングしてください。** 最初にペアリングした iPhone が基板の持ち主になります。それまでは近くのどの iPhone でもペアリングできてしまいます。",
    "after.pair": "基板を USB ポートか充電器で給電します。iPhone で MuseDive を開くと **MuseDive** という名前の基板が見つかり、iOS がペアリングを求めます。許可してください。",
    "after.assistive": "基板がポインターを動かせるように、iPhone の **AssistiveTouch** をオンにしてください（設定 > アクセシビリティ > タッチ > AssistiveTouch）。",
    "after.addPhone": "**iPhone を追加する:** 基板の Bluetooth の接続は同時に 1 本だけなので、まずペアリング済みの iPhone の Bluetooth をオフにします（または 設定 > Bluetooth で MuseDive の接続を解除）。次に **BOOT** を 3 秒押して離し、1 分以内に新しい iPhone をペアリングします。終わったら Bluetooth を元に戻してください。MuseDive アプリから窓を開くときも同じで、その iPhone が先に基板を手放す必要があります。",
    "after.forget": "**すべての iPhone を忘れる:** **BOOT** を 10〜20 秒押してから離します。基板が再起動したら、各 iPhone の 設定 > Bluetooth で MuseDive を削除して、ペアリングし直してください。",

    "check.summary": "インストール済みの場合：バージョンを確認",
    "check.note": "このページのファームウェアが動いている基板向けです。聞かれたら、その基板のポートを選んでください。",
    "check.button": "バージョンを確認",
    "version.asking": "基板にバージョンを問い合わせています…",
    "version.none": "基板からバージョンの応答がありませんでした。このページのファームウェアが動いていること、その基板のポートを選んだことを確かめてください。",
    "version.current": "この基板は {version} で動いています。このページがインストールするバージョンと同じです。",
    "version.other": "この基板は {version} で動いています。このページがインストールするのは {expected} です。",
    "version.writeTimeout": "シリアル書き込みが止まりました。基板を抜いてポートを解放し、挿し直してからやり直してください。",

    "flash.tooSmall": "このファームウェアには {needed} MB のフラッシュメモリが必要ですが、この基板には {size} MB しかありません。基板の内容は変えていません。",
    "flash.noMinimum": "このファームウェアに必要なフラッシュメモリの容量が分からないため、基板の内容は変えていません。ページを再読み込みして、もう一度インストールしてください。",
    "flash.notErased": "消去の前にこの基板のフラッシュメモリを確認できなかったため、消去も書き込みもしていません。基板を抜き差ししてから、もう一度インストールしてください。",

    "licences.heading": "ライセンスとソース",
    "licences.firmware": "ファームウェアは Apache License 2.0 のオープンソースで、MIT と BSD の条件の部品を含みます。次の表記を一緒に配っています:",
    "licences.page": "このページは ESP Web Tools（Apache-2.0）と、それに含まれるパッケージを使います。インストール中は esptool の書き込み用スタブを基板のメモリに読み込みます。スタブのライセンスは GPL-2.0-or-later で、ソースはこちらです:",
    "licences.privacy": "アカウントもトークンも要りません。このページは USB で基板とやり取りするだけで、どこにも何も送りません。",
    "footer.source": "ファームウェアのソース:",
  }),
});
