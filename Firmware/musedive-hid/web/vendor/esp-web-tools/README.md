# ESP Web Tools 10.4.0

Created 2026-12-16.

**Purpose:** the install button and dialog the installer page uses (Apache-2.0, by the ESPHome project). The `.js`
files are `dist/web/` of the npm package `esp-web-tools@10.4.0`, unchanged; `SOURCE.json` pins the tarball (URL,
SHA-512 integrity, SHA-256) and every file's SHA-256, and `web/tests/vendor.test.mjs` checks them.

| File | Contents |
|---|---|
| `*.js` | The bundle. `stub_flasher_*.js` carry esptool's flasher stubs, which run in the board's RAM while installing |
| `SOURCE.json` | Where the files came from and their hashes |
| `LICENSE` | ESP Web Tools' licence (Apache-2.0) |
| `THIRD_PARTY_LICENSES.md` | The packages the bundle includes (Lit, Material Web, esptool-js, pako, …) and their licences, and where the flasher stubs' source is |
| `LICENSE-GPL-2.0` | The flasher stubs' licence (GPL-2.0-or-later); their source is espressif/esptool-legacy-flasher-stub, at the releases `THIRD_PARTY_LICENSES.md` lists per chip (not esptool v4.6.1, which esptool-js's README names) |

`LICENSE`, `LICENSE-GPL-2.0` and `THIRD_PARTY_LICENSES.md` are copied from the Muse Gadget SDK's vendored copy of the
same release; the flasher stubs' section of `THIRD_PARTY_LICENSES.md` was corrected here (the SDK's copy names
esptool v4.6.1). To move to another version: `python3 -I web/vendor/fetch_esp_web_tools.py <version>`, update
`THIRD_PARTY_LICENSES.md` from that release's `package-lock.json`, match each `stub_flasher_*.js` again with the
esptool-legacy-flasher-stub release it came from (its stub table), and recheck `web/flasher-hooks.js` and the dialog
module's name in `web/page.js` against the new bundle.
