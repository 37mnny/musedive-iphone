# MuseDive HID firmware

Created 2026-12-16. [日本語](README.ja.md)

Firmware that turns an ordinary Bluetooth (BLE) ESP32 board into the board the MuseDive iPhone app drives:

- a **Bluetooth mouse and keyboard** for the iPhone (HID over GATT, used with AssistiveTouch), and
- the **AdvLink** command service, through which the app sends its pointer and key commands
  ([docs/BOARD-PROTOCOL.md](../../docs/BOARD-PROTOCOL.md)).

Muse runs inside the MuseDive app on the iPhone. This image has **no Muse SDK, no avatar, no voice (TTS), no
camera, no Wi-Fi code**, and it holds no token, password or key. `build.sh` fails if the link map shows the Muse
SDK's runtime, the avatar, TTS or `esp_new_jpeg`, or if Wi-Fi, IP or camera code puts any bytes into the image.

**Status (2026-12-16):** builds for the four chips below with ESP-IDF v6.0.3. It has **not run on hardware yet**.
The MuseDive app on `main` (f02f8c6) does not find a board named "MuseDive" yet: it needs the app change that drops
the board-name check in `Sources/Device/AdvLink.swift` first.

## Supported chips

| Chip | BOOT button | USB for flashing | Notes |
|---|---|---|---|
| ESP32-S3 | GPIO0 | the chip's own USB (`303a:1001`), no driver | Reference board: Seeed XIAO ESP32S3, with its own image (`xiao-esp32s3`, LED on GPIO21). Attach the XIAO's antenna. |
| ESP32-C3 | GPIO9 | the chip's own USB on most boards | Cheap "SuperMini" boards often have weak antennas. |
| ESP32-C6 | GPIO9 | the chip's own USB | Largest image (the Bluetooth controller runs from flash). |
| ESP32 (original) | GPIO0 | a USB-serial chip (CP210x `10c4:ea60`, CH340 `1a86:7523`, CH9102 `1a86:55d4`, CH343 `1a86:55d3`, FTDI `0403:6001`/`6010`/`6015`); Windows may need its driver | Bluetooth 4.2 is enough. The bootloader sits at 0x1000. |

ESP32-S2 and ESP32-P4 have no Bluetooth LE and cannot be used. Each chip gets one image: 4 MB flash in DIO mode, no
PSRAM. It boots on 4, 8 and 16 MB modules; modules with octal flash are not covered.

## Phones

- **Pair your iPhone right after flashing.** The first iPhone that bonds and connects becomes the owner. Until then
  any nearby iPhone could.
- Up to 4 phones are kept. A fifth replaces the oldest.
- Only an enrolled phone gets the mouse and keyboard and the command link. Any other device that connects gets
  nothing.
- A device that bonds while no new phone may enrol (a phone is enrolled and the window is closed) loses that bond
  and is disconnected at once. Any other link that is not an enrolled phone's is dropped after 30 s, unless a new
  phone may enrol, so no stranger can hold the board's one connection.

### Adding another phone

Open the **enrolment window**, then pair the new phone. One phone per opening: the window closes as soon as a new
phone enrols, or when its time runs out. Three ways to open it:

| How | Window |
|---|---|
| Let go of **BOOT** after holding it 3 to 10 s | 60 s |
| From MuseDive on an enrolled phone: AdvLink command `enroll.open [SECONDS]` | 1–120 s, 60 by default |
| On the USB console: `>enroll [SECONDS]` | 1–120 s, 60 by default |

The board keeps **one Bluetooth connection at a time**, and an iPhone it is paired with reconnects by itself. So
whichever way the window is opened, the enrolled phones have to let go of the board first (turn Bluetooth off, or
"Disconnect" in Settings → Bluetooth) so that the new phone can connect; turn it back on afterwards.

### Forgetting every phone

Hold **BOOT for 10 to 20 s, then let go**. The board erases every bond and the list of phones, then restarts. Then
remove "MuseDive" in Settings → Bluetooth on each iPhone ("Forget This Device"), and pair again. Both BOOT actions
happen only on the let-go (150 ms of release). A pin held low for more than 20 s (a USB-serial adapter's DTR, a
short) or from power-on never counts as a press.

### LED

Only on boards whose image names an LED (for now `xiao-esp32s3`): slow blink = waiting for a phone, on = the
MuseDive app is linked, fast blink = the enrolment window is open.

## Console

115200 baud, on UART0 and, on the S3, C3 and C6, also on the chip's own USB port. Only lines that start with `>`
are commands; everything else is the log. The browser installer uses `>version` to check the result of a flash.

| Line | Answer |
|---|---|
| `>version` | `@version 0.1.0` (a CI build: `@version 0.1.0+g<commit>`) |
| `>enroll [SECONDS]` | `@enroll open 60` |

## Flash layout (frozen)

`partitions_hid_4mb.csv`:

| Name | Offset | Size |
|---|---|---|
| bootloader | 0x0 (0x1000 on the original ESP32) | |
| partition table | 0x8000 | |
| factory (app) | 0x10000 | 0x1F0000 |
| nvs (bonds and enrolled phones) | 0x200000 | 0x10000 |

NVS sits **after** the app, so even a merged image written at 0x0 ends long before it, and an update keeps every
pairing. **This layout is frozen from the first release.** Moving NVS later would lose every pairing on every board.

## Building

Needs ESP-IDF v6.0.3, already exported in the shell (as in the `espressif/idf:v6.0.3` container). Nothing here
flashes a board.

```sh
. "$IDF_PATH/export.sh"
./build.sh                 # esp32s3 esp32c3 esp32c6 esp32
./build.sh esp32c3         # one chip
./build.sh xiao-esp32s3    # one board image (boards/)
./host-tests/run.sh        # enrolment rules and the status line, on the computer
```

Each build goes to `build-<name>/`: `musedive-hid.bin` (the app, at 0x10000), the bootloader and partition table,
`musedive-hid.map`, the size table, and `musedive-hid-<name>-full.bin` (a merged image to write at 0x0).

`build.sh` makes each `sdkconfig` afresh from `sdkconfig.defaults*` and `boards/`, so a change there always reaches
the next image; settings changed with `idf.py menuconfig` are not kept. Put them in those files.

The version is in `version.txt`. With `MUSEDIVE_COMMIT=<commit>` (CI sets it), `build.sh` adds `+g` and the commit's
first 7 digits, so the installer page tells two builds of one version apart. ESP-IDF builds it into the image, and
the console answers with it.

Measured on 2026-12-16 (ESP-IDF v6.0.3, not run):

| Image | App | Merged image | Static RAM used / left |
|---|---|---|---|
| esp32s3 | 501,984 B | 567,520 B | DIRAM 90,919 B / 250,841 B |
| esp32c3 | 520,800 B | 586,336 B | DRAM 94,875 B / 226,421 B |
| esp32c6 | 660,480 B | 726,016 B | DIRAM 95,637 B / 356,475 B |
| esp32 | 487,312 B | 552,848 B | DRAM 27,787 B / 96,793 B; IRAM 94,127 B / 36,945 B |
| xiao-esp32s3 | 501,984 B | 567,520 B | as esp32s3 |

## Files

| Path | Contents |
|---|---|
| `build.sh` | Builds one or all images, prints sizes, makes the merged image, runs the licence guard |
| `version.txt` | The firmware version |
| `sdkconfig.defaults`, `sdkconfig.defaults.<chip>` | Settings for every chip / per chip (board id, BOOT pin, USB console) |
| `boards/` | Board images: settings layered on a chip's (LED pins) |
| `partitions_hid_4mb.csv` | The frozen flash layout |
| `main/` | The BLE host, the BOOT button and LED, the console |
| `components/advp_core/` | Mouse, keyboard and AdvLink: GATT table, trust and enrolment, command worker |
| `host-tests/` | Tests of the pure parts on the computer |
| `LICENSES/` | The notices that go with the built image |
| `web/` | The browser installer page's source, its tests and the vendored ESP Web Tools |

`components/advp_core` started as a copy of `../advpilot-fw/components/advpilot_bridge/advp_ble.c` and `advp_cmd.c`
(the Stack-chan / Muse build). Its README lists what was cut. The two are to be merged into one shared core later;
until then, a fix in one belongs in the other too.

## Installer page

`web/` is the source of a browser installer (ESP Web Tools over Web Serial, in desktop Chrome or Edge). One manifest
covers the four chips, and ESP Web Tools picks the build for the chip it finds. It writes the bootloader, the
partition table and the app as separate parts, never the merged image, so NVS at 0x200000 and every pairing stay
unless the user ticks "Erase device". Afterwards the page asks the board `>version` and compares.

```sh
./build.sh
python3 -I web/assemble_site.py site build-esp32s3 build-esp32c3 build-esp32c6 build-esp32
python3 -m http.server 8000 --bind 127.0.0.1 --directory site    # http://localhost:8000/
```

Web Serial needs https or `localhost`. `site/` is git-ignored, and nothing here publishes it. See
[web/README.md](web/README.md).

## CI

[`.github/workflows/firmware.yml`](../../.github/workflows/firmware.yml) builds the four images in the
`espressif/idf:v6.0.3` container (pinned by digest), runs the host tests and the installer's tests, assembles the
installer site, and keeps the results as workflow artifacts for 14 days. A push to `main` of the public repository
also publishes the installer page to GitHub Pages: <https://notef-neighbor.github.io/musedive-iphone/>. There are no
releases.

## Licences

The code is Apache-2.0 (the repository's `LICENSE` and `NOTICE`). Some files are modeled on the Muse Gadget SDK
(Apache-2.0, Meta) and say so in their headers. The HID report map follows TinyUSB's templates (MIT).

The built image may be distributed together with [LICENSES/](LICENSES/README.md), which holds the notices of
everything it links (ESP-IDF, NimBLE, TinyCrypt, FreeRTOS, picolibc, TLSF, the Xtensa HAL, TinyUSB), checked against
the link maps. The installer site carries the same files under `licenses/`. The Stack-chan / Muse build in
`../advpilot-fw/` is not distributed ([THIRD_PARTY_NOTICES.md](../../THIRD_PARTY_NOTICES.md)).
