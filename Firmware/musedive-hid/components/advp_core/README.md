# advp_core

Created 2026-12-16.

**Purpose:** the Bluetooth mouse + keyboard and the AdvLink command service the MuseDive app drives, with no Muse
SDK, no board pins and no BLE host of its own. The host (`../../main/musedive_host.c`) registers `advp_services()`,
calls `advp_configure_host()` once and passes every GAP event to `advp_gap_event()`.

| File | Contents |
|---|---|
| `include/advp.h` | The core's API and its weak hooks |
| `include/advp_enroll.h`, `advp_enroll.c` | Which bonded centrals may drive: first phone, enrolment window, at most 4 phones, refusing the rest; which bond goes when the store is full (pure, host-tested) |
| `include/advp_status.h`, `advp_status.c` | The status JSON, always under 180 bytes (pure, host-tested) |
| `advp_internal.h` | What `advp_ble.c`, `advp_gatt.c` and `advp_trust.c` share |
| `advp_gatt.c` | The GATT table: AdvLink `6e400001-…` (cmd, reply, status, net) and HID `0x1812` with the 3-report map |
| `advp_ble.c` | Link state, notifications, HID reports, status, GAP events; drops a refused central's bond and link, and a link that is not an enrolled phone's after 30 s unless a phone may enrol |
| `advp_trust.c` | Enrolment applied: the phone list in NVS (namespace `advp`), the window, unpairing a phone the list drops, the bond store's overflow policy (`advp_store_status()`), forgetting every phone |
| `advp_cmd.c` | The paced HID worker for the app's lines (`move`, `click`, `flick`, `key`, `type`, …, `enroll.open`) |

## Where it came from

`advp_ble.c` and `advp_cmd.c` were copied from `../../../advpilot-fw/components/advpilot_bridge` (the Stack-chan /
Muse build) and cut loose from the Muse SDK:

| Before | Here |
|---|---|
| Registered as a companion of the SDK's Link BLE server | Exported functions; `main/musedive_host.c` is the host |
| Advertised only while the Muse session was live | The host advertises whenever no phone is connected |
| `"muse":"up"/"down"` from `noise_ctrl_session_live()` | Weak `advp_muse_state()`, `"app"` by default |
| Board id from `CONFIG_MUSE_BOARD_*` | Weak `advp_board_id()`, overridden from `CONFIG_MUSEDIVE_BOARD_ID` |
| Job ledger in the status, `jobdone` / `joback` | Weak `advp_status_job()`, `advp_job_tick()`, `advp_job_link_ready()`, `advp_cmd_ext()` |
| Muse's own `hid.*` commands (cJSON results over Noise) | Removed |
| Camera self-test at start | Removed |
| Enrolment window never opened after the first phone | BOOT 3 s, console `>enroll`, AdvLink `enroll.open`; one phone per opening |
| Any GAP event changed the link state | Events for a handle other than the phone's link are ignored |
| A central that bonded outside the window kept its bond and could hold the link | Its bond and link are dropped; a link that is not an enrolled phone's is dropped after 30 s unless a phone may enrol |
| A full bond store dropped its oldest bond | It drops a stranger's bond, or the phone the new enrolment drops, or nothing |
| `move` / `flick` took any distance | DX and DY within ±4000, else `err out of range` |

The headers that credit the Muse Gadget SDK and the TinyUSB report-map note were kept.
