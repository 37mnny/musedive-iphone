#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
# 表示の言語は ADVPILOT_SIM_LANG（既定は ja）。ja 以外は build/shots-<言語>/ に出す。
lang="${ADVPILOT_SIM_LANG:-ja}"
shots=build/shots
[[ "$lang" == ja ]] || shots="build/shots-$lang"
mkdir -p "$shots"
# 既定は入っている中でいちばん新しい iOS。端末の種類も環境変数で変えられ、組み合わせごとに別のシミュレータを作る。
runtime="${ADVPILOT_SIM_RUNTIME:-$(xcrun simctl list runtimes available | awk '{print $NF}' \
    | grep -E '^com\.apple\.CoreSimulator\.SimRuntime\.iOS-[0-9]+(-[0-9]+)*$' | sort -V | tail -1 || true)}"
bundle="${ADVPILOT_BUNDLE_ID:-$(sed -n 's/.*PRODUCT_BUNDLE_IDENTIFIER = \([^;]*\);.*/\1/p' AdvPilot.xcodeproj/project.pbxproj | head -1)}"
[[ -n "$runtime" ]] || { echo "iOS のシミュレータのランタイムがありません" >&2; exit 1; }
simulator() {
    local file="build/ui-$1-$3-${runtime##*.}-id"
    if [[ ! -s "$file" ]] || ! xcrun simctl list devices available | grep -F "($(cat "$file"))" >/dev/null; then
        xcrun simctl create "$2" "com.apple.CoreSimulator.SimDeviceType.$3" "$runtime" > "$file" || {
            rm -f "$file"
            echo "シミュレータを作れません: $3 / $runtime" >&2
            return 1
        }
    fi
    cat "$file"
}
app=build/sim/Build/Products/Debug-iphonesimulator/AdvPilot.app
phone=$(simulator sim AgentFlickShots "${ADVPILOT_SIM_PHONE:-iPhone-14}") || exit 1
island=$(simulator di AgentFlickIsland "${ADVPILOT_SIM_ISLAND:-iPhone-17-Pro}") || exit 1
xcrun simctl bootstatus "$phone" -b
bash Scripts/fetch-muse-pixel.sh
xcodebuild -project AdvPilot.xcodeproj -scheme AdvPilot -configuration Debug -destination "id=$phone" \
    -derivedDataPath build/sim CODE_SIGNING_ALLOWED=NO build >build/shots-build.log 2>&1 || {
        grep 'error:' build/shots-build.log
        exit 1
    }
xcrun simctl install "$phone" "$app"
stages=(home-first home-idle home-failed home-preparing home-ready home-waiting home-working home-result home-bubble
        talk-preparing talk-listening talk-thinking talk-answering)
others=(setup details muse bridge plan click-test cover)
launch() {
    SIMCTL_CHILD_ADVPILOT_GALLERY=$2 xcrun simctl launch --terminate-running-process "$1" "$bundle" \
        -AppleLanguages "($lang)" -AppleLocale "$([[ $lang == ja ]] && echo ja_JP || echo en_US)"
    sleep 2
}
shoot() {
    local mode=$1
    shift
    for name in "$@"; do
        launch "$phone" "$name"
        xcrun simctl io "$phone" screenshot "$shots/$name-$mode.png"
    done
}
xcrun simctl ui "$phone" content_size large
for mode in light dark; do
    xcrun simctl ui "$phone" appearance "$mode"
    shoot "$mode" "${stages[@]}" "${others[@]}"
done
xcrun simctl ui "$phone" appearance light
xcrun simctl ui "$phone" content_size accessibility-extra-extra-extra-large
shoot ax "${stages[@]}" "${others[@]}"
xcrun simctl ui "$phone" content_size large
xcrun simctl bootstatus "$island" -b
xcrun simctl install "$island" "$app"
launch "$island" la-listening
xcrun simctl launch "$island" com.apple.Preferences
sleep 8
xcrun simctl io "$island" screenshot --mask=black "$shots/la-listening.png"
