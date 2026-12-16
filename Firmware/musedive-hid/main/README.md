# main

Created 2026-12-16.

**Purpose:** the board around the core: start-up, the Bluetooth LE host, the BOOT button and LED, and the serial
console. Everything that depends on the board's pins or on how the image is flashed lives here, not in
`components/advp_core`.

| File | Contents |
|---|---|
| `main.c` | `app_main`: NVS, then the console, the host and the board |
| `musedive.h` | The three start functions |
| `musedive_host.c` | Standalone NimBLE host: GATT services from the core, Just Works bonding, advertising whenever no phone is connected (flags, HID `0x1812`, the AdvLink UUID, mouse appearance; the name `MuseDive` in the scan response), re-pairing after "Forget This Device"; the bond store's overflow policy is the core's `advp_store_status()` |
| `musedive_board.c` | `advp_board_id()` from `CONFIG_MUSEDIVE_BOARD_ID`; BOOT let go after 3–10 s opens the enrolment window for 60 s, after 10–20 s forgets every phone (a let-go needs 150 ms of release; a pin low for longer than 20 s is ignored); the LED pattern |
| `musedive_console.c` | `>version` → `@version X` and `>enroll [SECONDS]` → `@enroll open N`, on UART0 and the chip's own USB port |
| `Kconfig.projbuild` | `MUSEDIVE_BOARD_ID`, `MUSEDIVE_BUTTON_GPIO`, `MUSEDIVE_LED_GPIO`, `MUSEDIVE_LED_ACTIVE_LOW` (set per chip in `../sdkconfig.defaults.<chip>` and per board in `../boards/`) |
