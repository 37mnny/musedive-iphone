# Installer page

Created 2026-12-16.

**Purpose:** the source of the browser page that installs the MuseDive HID firmware on an ESP32 board over Web
Serial (desktop Chrome or Edge), using ESP Web Tools. It started as a copy of the Muse Gadget SDK's `web-flasher/`
(Apache-2.0, Meta; the copied files keep their header and say what changed). The SDK's token, Wi-Fi and
device-settings steps are gone: this firmware has none of them.

How it installs:

- One manifest, `firmware/manifest.json`, lists a build for each chip (ESP32-S3, C3, C6, ESP32). ESP Web Tools picks
  the one for the chip it finds.
- Each build is three parts written separately (never the merged image): the bootloader at 0x1000 on the ESP32 and
  0x0 on the others, the partition table at 0x8000, the app at 0x10000. `make_manifest.py` refuses anything else,
  a partition table whose nvs partition is not exactly 0x200000 (0x10000 bytes), or a part that would reach it, so
  NVS (bonds and enrolled phones) is not touched or moved unless the user ticks "Erase device".
- Parts are named by their content's SHA-256, so a browser never mixes an old cached part with a new manifest.
- Only the USB devices these boards show up as are offered: `303a:1001` (the chip's own USB), `10c4:ea60` (CP210x),
  `1a86:7523` (CH340), `1a86:55d4` (CH9102), `1a86:55d3` (CH343), `0403:6001`, `0403:6010`, `0403:6015` (FTDI). The
  "Show all serial ports" box lifts the filter; the page points to it first when no port appears.
- Before erasing or writing, the board's flash must be at least the manifest's `min_flash_bytes`.
- Afterwards the page reads the version back (the console's answer to `>version`, or the boot log's `App version`
  line) and compares it with the manifest's.
- English by default, Japanese by the language switch (`strings.js`). The CSP allows scripts from the site only.

## Publishing

The `deploy` job of `.github/workflows/firmware.yml` publishes `site/` to GitHub Pages on every push to `main` of the
public repository: <https://notef-neighbor.github.io/musedive-iphone/>. The app finds the board by the AdvLink
service, whatever its name (`Sources/Device/AdvLink.swift`).

## Building the site

```sh
../build.sh
python3 -I assemble_site.py ../site ../build-esp32s3 ../build-esp32c3 ../build-esp32c6 ../build-esp32
python3 -m http.server 8000 --bind 127.0.0.1 --directory ../site    # http://localhost:8000/
```

`--source URL --commit SHA` adds a source link to the footer (CI passes the repository and commit). The site folder
is git-ignored. Nothing here deploys it.

## Files

| Path | Contents |
|---|---|
| `index.html` | The page: before you start, install, after installing, version check, licences |
| `page.js` | Loads the manifest, wires the install button, the version check and the log |
| `flasher-hooks.js` | Hooks into ESP Web Tools: the USB filter, the flash-size check, the install dialog's steps |
| `flasher-core.js` | The USB list, version-line parsing, stop messages, the session log |
| `version-read.js` | Reads the version back over Web Serial, with DTR and RTS low so the board is not reset |
| `i18n.js`, `strings.js` | The language switch and the page's text in English and Japanese |
| `make_manifest.py` | Copies each build's three parts and writes the one manifest |
| `stamp_modules.py` | Adds `?v=` to the page's module URLs so a new site never runs old cached modules |
| `assemble_site.py` | Builds the site: page, firmware, licences, `build.json` |
| `vendor/` | ESP Web Tools 10.4.0 and the script that fetches it |
| `tests/` | The page's tests (Node) and the site's tests (Python) |
