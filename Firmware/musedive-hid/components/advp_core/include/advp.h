#pragma once

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

struct ble_gatt_svc_def;
struct ble_gap_event;
struct ble_store_status_event;

/* ---- What the BLE host takes from the core (musedive_host.c here) ---- */

#define ADVP_APPEARANCE 0x03C2   /* mouse, as the earlier firmware advertised */

const struct ble_gatt_svc_def *advp_services(void);
/* The AdvLink service UUID, 16 bytes little-endian, for the advertisement. */
const uint8_t *advp_adv_uuid128(void);
/* After nimble_port_init(), before the host syncs: bonding keys, the HID worker and the timers. */
void advp_configure_host(void);
/* Every GAP event of the host's callback. */
int advp_gap_event(struct ble_gap_event *event);
/* ble_hs_cfg.store_status_cb: when the bond store is full, it drops only a bond the enrolment rules can spare. */
int advp_store_status(struct ble_store_status_event *event, void *arg);

/* ---- The link to the phone (advp_ble.c, advp_cmd.c) ---- */

typedef struct {
    bool connected, encrypted, bonded;
    bool app;            /* the app subscribed to replies on a trusted link */
    bool hid;            /* the phone's HID host takes the mouse report */
    uint16_t mtu;
} advp_link_t;

void advp_link(advp_link_t *out);
/* One line to the app on the reply characteristic. False when it does not fit the link or nobody listens. */
bool advp_notify_line(const char *line);

/* ---- Enrolment: which bonded phones may drive (advp_enroll.h holds the rules, advp_trust.c applies them) ----
 * A central that bonds when it can't enrol loses its bond and its link at once. A link that is not an enrolled
 * phone's is dropped after ADVP_UNTRUSTED_LINK_S unless a new phone may enrol, so nothing holds the board's one
 * connection. */

#define ADVP_UNTRUSTED_LINK_S 30   /* well above what an enrolled phone needs to encrypt; shorter frees the link sooner */

/* Any task. Opens the window for a new phone for at most ADVP_ENROLL_MAX_S; returns the seconds opened. */
unsigned advp_enroll_open(unsigned seconds);
unsigned advp_enroll_left(void);
/* Any task, once the host runs: forgets every bond and enrolled phone, then restarts. */
void advp_forget_all(void);

/* ---- The HID worker: one command at a time, in arrival order (advp_cmd.c) ---- */

void advp_cmd_start(void);
/* An app line "<id> <command>"; its reply goes out as "<id> ok[ text]" or "<id> err <why>". False: queue full. */
bool advp_queue_app_command(const char *line);

/* HID reports (advp_ble.c). False when the phone does not take the report. */
bool advp_hid_mouse(uint8_t buttons, int8_t dx, int8_t dy, int8_t wheel, int8_t pan);
bool advp_hid_keyboard(uint8_t modifiers, const uint8_t keys[6]);
bool advp_hid_consumer(uint16_t usage);

/* ---- Hooks with weak defaults, for what the board around the core knows ----
 * A component that overrides one must be linked in whole (WHOLE_ARCHIVE or referenced from main): the linker
 * never pulls an archive member only to replace a weak symbol it already has. */

const char *advp_board_id(void);        /* status "board"; default: the chip, e.g. "esp32c3" */
const char *advp_muse_state(void);      /* status "muse"; default "app": Muse runs in the phone app */
const char *advp_status_job(void);      /* status "job"; default "": no jobs from the board */
void advp_job_tick(void);               /* once a second */
void advp_job_link_ready(void);         /* the app subscribed to replies on a trusted link */
/* An app verb the core does not know. False leaves it unknown; true means reply was written. */
bool advp_cmd_ext(const char *verb, const char *rest, char *reply, size_t cap);

#ifdef __cplusplus
}
#endif
