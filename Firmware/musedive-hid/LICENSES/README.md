# Licences for the MuseDive HID image

Created 2026-12-16.

**Purpose:** the notices that go with every copy of the built MuseDive HID firmware (`.bin`). Whoever passes the image
on (the installer page, a release, a person) ships this folder with it. The installer page serves it at `licenses/`.

The image may be distributed: everything in it is under Apache-2.0, MIT or BSD terms. It has no Muse Gadget SDK
runtime, no avatar, no voice (TTS), no `esp_new_jpeg`, and no Wi-Fi, IP or camera code; `build.sh` fails if the link
map shows any of them.

## Files

| File | What it covers | Taken from |
|---|---|---|
| `Apache-2.0.txt` | MuseDive's own code; ESP-IDF and Espressif's binary libraries; NimBLE; Mbed TLS / TF-PSA-Crypto | the repository's `LICENSE` (must stay identical; `web/assemble_site.py` checks) |
| `NOTICE.txt` | MuseDive's copyright and the code it builds on | the repository's `NOTICE` (must stay identical) |
| `NimBLE-NOTICE.txt` | Apache Mynewt NimBLE, the Bluetooth host | ESP-IDF v6.0.3 `components/bt/host/nimble/nimble/NOTICE` |
| `NimBLE-LICENSE.txt` | NimBLE's licence with its list of bundled code | ESP-IDF v6.0.3 `components/bt/host/nimble/nimble/LICENSE` |
| `NimBLE-BSD-3-Clause.txt` | BSD code NimBLE bundles that is in the image (`queue.h`, `os_mbuf.c`) | the headers of those two files |
| `TinyCrypt-BSD-3-Clause.txt` | TinyCrypt and micro-ecc, the pairing crypto (`CONFIG_BT_SMP_CRYPTO_STACK_TINYCRYPT`) | ESP-IDF v6.0.3 `components/bt/common/tinycrypt/LICENSE` |
| `FreeRTOS-MIT.txt` | FreeRTOS kernel | ESP-IDF v6.0.3 `components/freertos/FreeRTOS-Kernel/LICENSE.md` and the copyright line of its `tasks.c` |
| `picolibc-COPYING.txt` | picolibc, the C library | `share/licenses/picolibc/COPYING.picolibc` of Espressif's GCC 15.2.0 toolchain (`esp-15.2.0_20251204`) |
| `TLSF-BSD-3-Clause.txt` | TLSF, the heap allocator (compiled in on ESP32, S3 and C3; the C6 uses its ROM copy) | upstream `tlsf.h` at commit `0f69696` (ESP-IDF's copy carries only an SPDX line) |
| `Xtensa-HAL-MIT.txt` | Xtensa HAL and Xtensa interrupt code (ESP32 and ESP32-S3 only) | ESP-IDF v6.0.3 `components/xtensa` |
| `TinyUSB-MIT.txt` | the HID report map, which follows TinyUSB's templates | TinyUSB `LICENSE` at tag `0.21.0` |
| `esp32-iphone-agent-MIT.txt` | ESP32 iPhone Agent, which `NOTICE.txt` names. Its code is in the iOS app (`Sources/Device/ScreenFeed.swift`); the firmware only speaks the same command protocol and copies none of it. The text is here so that every notice `NOTICE.txt` points to travels with the image | the MIT text in the repository's `THIRD_PARTY_NOTICES.md` |

## What is in the image

Checked on 2026-12-16 against the link maps of the four builds (`./build.sh`, then
`python -m esp_idf_size --archives build-<chip>/musedive-hid.map`). Only archives that put bytes into the image are
listed.

| Part | Archives | Licence | File |
|---|---|---|---|
| MuseDive (`main/`, `components/advp_core/`) | `libmain.a`, `libadvp_core.a` | Apache-2.0. Some files follow the Muse Gadget SDK (Apache-2.0, Meta) and say so in their headers | `Apache-2.0.txt`, `NOTICE.txt`, `TinyUSB-MIT.txt` |
| ESP-IDF v6.0.3 (system, drivers, NVS, heap, log, bootloader, partition table) | `libesp_*.a`, `libhal.a`, `libsoc.a`, `libspi_flash.a`, `libnvs_flash.a`, `libheap.a`, `libvfs.a`, `libriscv.a` (C3, C6), … | Apache-2.0 | `Apache-2.0.txt` |
| Espressif's Bluetooth controller, PHY and coexistence libraries | `libbtdm_app.a` (ESP32, S3, C3), `libble_app.a` (C6), `libbtbb.a`, `libphy.a`, `libcoexist.a`, `librtc.a` (ESP32) | Apache-2.0 (object form) | `Apache-2.0.txt` |
| NimBLE host | `libbt.a` | Apache-2.0 with a NOTICE; bundled BSD code | `NimBLE-*.txt` |
| TinyCrypt with micro-ecc | `libbt.a` | BSD-3-Clause, BSD-2-Clause | `TinyCrypt-BSD-3-Clause.txt` |
| FreeRTOS | `libfreertos.a` | MIT | `FreeRTOS-MIT.txt` |
| TLSF | `libheap.a` | BSD-3-Clause | `TLSF-BSD-3-Clause.txt` |
| TF-PSA-Crypto (Mbed TLS), about 1.3 KB of PSA start-up code | `libtfpsacrypto.a`, `libmbedtls.a` | Apache-2.0 OR GPL-2.0-or-later; taken under Apache-2.0. Copyright The Mbed TLS Contributors | `Apache-2.0.txt` |
| picolibc | `libc.a` | BSD and similar | `picolibc-COPYING.txt` |
| Xtensa HAL | `libxt_hal.a`, `libxtensa.a` (ESP32, S3) | MIT | `Xtensa-HAL-MIT.txt` |
| GCC runtime | `libgcc.a`, `libstdc++.a` (a few hundred bytes) | GPL-3.0 with the GCC Runtime Library Exception | none needed |

Not in the image: the Muse Gadget SDK's firmware and its Jollybot avatar, sanoTTS and Open JTalk, `esp_new_jpeg`,
LVGL, cJSON, Wi-Fi and lwIP code. The chips' mask ROM is not part of the image.

## Not covered here

- The installer page also hands the browser ESP Web Tools (Apache-2.0) and esptool's flasher stubs
  (GPL-2.0-or-later). Their notices are in `../web/vendor/esp-web-tools/`.
- When a new component starts to put bytes into the image (an ESP-IDF update, a new `REQUIRES`), check the archive list
  above again and add its notice here.
