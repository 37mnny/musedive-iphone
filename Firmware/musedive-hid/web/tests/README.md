# Installer page tests

Created 2026-12-16.

**Purpose:** tests of the installer page that run on a computer, without a browser or a board.

```sh
node --test tests/*.test.mjs
python3 -m unittest discover -s tests -p 'test_*.py'
```

(run from `web/`; CI runs both)

| File | What it checks |
|---|---|
| `flasher-core.test.mjs` | Version lines from the console and the boot log, the version compare, stop messages, the session log |
| `flasher-hooks.test.mjs` | The flash-size checks before erasing and writing, the erase question, the USB filter |
| `version-read.test.mjs` | Opening, retrying and closing the port around the version read, with a fake serial port |
| `i18n.test.mjs` | Both languages have the same keys, placeholders and markup; every key the page uses exists; the language choice |
| `vendor.test.mjs` | The vendored files match `SOURCE.json`; the CSP runs the site's scripts only; every module the page imports is there |
| `test_site.py` | The manifest (chips, offsets, content names, refusing an nvs partition that is not at 0x200000 or a part that reaches it) and the assembled site |

The `.mjs` files that share a name with the Muse Gadget SDK's `web-flasher/tests/` started as copies of them
(Apache-2.0, Meta; header kept).
