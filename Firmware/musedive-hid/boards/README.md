# boards

Created 2026-12-16.

**Purpose:** settings for a particular board, layered after `../sdkconfig.defaults` and the chip's
`../sdkconfig.defaults.<chip>`. A generic chip image uses the BOOT button only and drives no other pin; a board
image adds what that board has. `../build.sh <board>` builds one; it reads the chip from the file's
`CONFIG_IDF_TARGET` line.

| File | Board |
|---|---|
| `sdkconfig.board.xiao-esp32s3` | Seeed Studio XIAO ESP32S3: board id `xiao-esp32s3`, LED on GPIO21 (lit when low) |
