#!/usr/bin/env bash
# Builds the MuseDive HID image without flashing anything.
#
#   ./build.sh [all]              the four chips: esp32s3 esp32c3 esp32c6 esp32
#   ./build.sh esp32c3            one chip
#   ./build.sh xiao-esp32s3       one board (boards/sdkconfig.board.<board>)
#   ./build.sh all xiao-esp32s3   any mix of the above
#
# Each goes to build-<name>/: the app, its link map and sizes, and musedive-hid-<name>-full.bin, a merged image
# to write at 0x0. The build fails when the image links anything that must not be distributed (see FORBIDDEN).
# ESP-IDF v6.0.3 must already be exported (". $IDF_PATH/export.sh"; the espressif/idf container has it).
# MUSEDIVE_COMMIT=<hex> (CI sets it) makes the version "<version.txt>+g<first 7>", so builds of one version differ.
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
chips=(esp32s3 esp32c3 esp32c6 esp32)

# Licence guard, on the whole link map: the Jollybot avatar, sanoTTS / Open JTalk, esp_new_jpeg (Espressif-chips-only
# licence) and the Muse SDK's runtime (its components' archives, Link's BLE server, the Noise session and its xplat
# libraries).
FORBIDDEN='muse_pixel|happy_anim|jollybot|sanotts|open_?jtalk|esp_new_jpeg|libmuse(_[a-z_]+)?\.a|muse_gadget|musegadget|mg_hogp|mg_link_setup|mg_device_session|mg_session_seal|mg_rng|noise_ctrl_|noise_control|noise_core|noise_device_key_auth|ble_server_set_companion|lib(capabilities_registry|product_info|secure_random|network_proxy|log_tee|m5stack_corematrix)\.a'
# Archives that must put no bytes into the image: Wi-Fi, IP and any camera driver. The map names Wi-Fi archives
# even when the linker drops all of them, so these are checked on the per-archive sizes, not the map's text.
FORBIDDEN_ARCHIVES='^lib(net80211|pp|mesh|wpa_supplicant|lwip|esp_netif|[a-z0-9_-]*camera[a-z0-9_-]*)\.a$'

die() { echo "build.sh: $*" >&2; exit 1; }

[ -n "${IDF_PATH:-}" ] && command -v idf.py >/dev/null || die "ESP-IDF is not exported (run . \"\$IDF_PATH/export.sh\" first)"
commit="${MUSEDIVE_COMMIT:-}"
[ -z "$commit" ] || [[ "$commit" =~ ^[0-9a-f]{7,40}$ ]] || die "MUSEDIVE_COMMIT must be a commit hash"

# Archives with bytes in the image, one name per line.
archives_in_image() {
    python -m esp_idf_size --archives --format json2 "$1" |
        python -c 'import json, os, sys; [print(os.path.basename(a)) for a, v in json.load(sys.stdin).items() if v["size"]]'
}

build_one() {
    local name="$1" chip defaults="$here/sdkconfig.defaults" overlay="$here/boards/sdkconfig.board.$1"
    if [ -f "$overlay" ]; then
        chip="$(sed -n 's/^CONFIG_IDF_TARGET="\([a-z0-9]*\)"$/\1/p' "$overlay")"
        [ -n "$chip" ] || die "$overlay has no CONFIG_IDF_TARGET line"
        defaults="$defaults;$overlay"
    else
        chip="$name"
        [[ " ${chips[*]} " == *" $chip "* ]] || die "unknown chip or board: $name (chips: ${chips[*]}; boards: boards/)"
    fi

    local dir="$here/build-$name"
    echo "==> $name ($chip) in build-$name"
    # The defaults files are the only settings: an sdkconfig left from an earlier build would keep its old values.
    rm -f "$dir/sdkconfig" "$dir/sdkconfig.old"
    IDF_TARGET="$chip" idf.py -C "$here" -B "$dir" -DIDF_TARGET="$chip" -DSDKCONFIG="$dir/sdkconfig" \
        -DSDKCONFIG_DEFAULTS="$defaults" -DMUSEDIVE_COMMIT="$commit" build
    idf.py -C "$here" -B "$dir" size
    idf.py -C "$here" -B "$dir" merge-bin -o "musedive-hid-$name-full.bin"

    local map="$dir/musedive-hid.map"
    [ -s "$map" ] || die "no link map at $map"
    if grep -Eiq "$FORBIDDEN" "$map"; then
        grep -Eio "$FORBIDDEN" "$map" | sort | uniq -c >&2
        die "$name links code that must not be distributed (listed above)"
    fi
    local archives
    archives="$(archives_in_image "$map")"
    [ -n "$archives" ] || die "no archive sizes from $map"
    if grep -Eq "$FORBIDDEN_ARCHIVES" <<<"$archives"; then
        grep -E "$FORBIDDEN_ARCHIVES" <<<"$archives" >&2
        die "$name puts Wi-Fi, IP or camera code into the image (listed above)"
    fi
    echo "==> $name: licence guard passed; $(wc -c <"$dir/musedive-hid.bin" | tr -d ' ') byte app," \
         "merged image build-$name/musedive-hid-$name-full.bin"
}

[ $# -gt 0 ] || set -- all
for name in "$@"; do
    if [ "$name" = all ]; then
        for chip in "${chips[@]}"; do build_one "$chip"; done
    else
        build_one "$name"
    fi
done
