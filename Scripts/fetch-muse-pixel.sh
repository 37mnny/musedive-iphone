#!/usr/bin/env bash
# Muse の標準アバターの描画本体（muse_pixel.c）を Muse Gadget SDK から ThirdParty/MusePixel/ に取ってくる。
# このリポジトリには入れていない。中身が固定のコミットの物と同じかを SHA-256 で確かめる。
set -euo pipefail
cd "$(dirname "$0")/.."
commit="6a1630e38ee1444b648beea70b02a2ef10bc9ac1"
sha256="9495dbf389fe02ce66ff6fcadf5b71f5bd31f4be44ec05a99437f4707adb94f7"
target="ThirdParty/MusePixel/muse_pixel.c"
matches() { [ -f "$1" ] && [ "$(shasum -a 256 "$1" | cut -d ' ' -f 1)" = "$sha256" ]; }
matches "$target" && exit 0
tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT
curl -fsSL -o "$tmp" "https://raw.githubusercontent.com/facebookincubator/muse-gadget-sdk/$commit/esp32/avatar/muse_pixel.c" \
    || { echo "muse_pixel.c を取れませんでした（ネットワークを確かめてください）" >&2; exit 1; }
matches "$tmp" || { echo "取った muse_pixel.c が commit ${commit:0:7} の物と違います" >&2; exit 1; }
mv "$tmp" "$target"
echo "取得しました: ${target}（muse-gadget-sdk ${commit:0:7}）"
