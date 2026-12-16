# Vendored code for the installer page

Created 2026-12-16.

**Purpose:** third-party code the installer page serves from its own site, so its Content-Security-Policy can allow
scripts from the site alone.

| Path | Contents |
|---|---|
| `fetch_esp_web_tools.py` | Downloads an ESP Web Tools release from npm, checks it against the registry's SHA-512 integrity, and writes it to `esp-web-tools/` with `SOURCE.json`. `--check` compares instead (CI runs it). Copied from the Muse Gadget SDK (Apache-2.0, Meta; header kept) |
| `esp-web-tools/` | ESP Web Tools 10.4.0's browser bundle, exactly as npm ships it, with its licences |
