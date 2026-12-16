# MusePixel

2026-12-16

基板と同じ標準アバターをアプリ、小窓、ライブアクティビティ、アイコンに表示する。
[facebookincubator/muse-gadget-sdk](https://github.com/facebookincubator/muse-gadget-sdk/tree/6a1630e) の commit `6a1630e` の物を変更せずに使う。

| ファイル | 中身 | 置き場所 |
|---|---|---|
| `muse_pixel.h` | ポーズと描画 API | このリポジトリ（SDK の `esp32/components/muse/`） |
| `muse_speaking.h` | 発話の動き | このリポジトリ（同上） |
| `muse_state.h` | 状態の定義 | このリポジトリ（同上） |
| `muse_pixel.c` | 64 × 64 の描画処理 | リポジトリには入れない。`bash Scripts/fetch-muse-pixel.sh` が SDK の `esp32/avatar/` から取り、SHA-256 で確かめる |

`Scripts/test.sh`、`Scripts/device.sh build`、`Scripts/sim-shots.sh` は最初に取得スクリプトを呼ぶ。Xcode から直接ビルドする時と、`Scripts/make-icon.swift` の手順でアイコンを作り直す時は、先に一度 `bash Scripts/fetch-muse-pixel.sh` を実行する。
