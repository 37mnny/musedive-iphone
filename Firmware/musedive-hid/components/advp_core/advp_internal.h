#pragma once

/* Shared inside advp_core (advp_ble.c: link state, advp_gatt.c: the GATT table, advp_trust.c: enrolment and
 * bonds); not for the rest of the firmware. */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#include "advp_enroll.h"
#include "host/ble_hs.h"

#define REPORT_MOUSE 1
#define REPORT_KEYBOARD 2
#define REPORT_CONSUMER 3

typedef struct {
    uint16_t reply, status, input[REPORT_CONSUMER + 1];   /* filled by NimBLE when the table is registered */
} advp_handles_t;

extern advp_handles_t advp_handles;
extern uint8_t advp_keyboard_leds;

/* The enrolled phone's encrypted, bonded link. */
bool advp_trusted(uint16_t conn);
/* advp_status_json() for this moment; usable when 0 < result < cap. */
int advp_status_now(char *out, size_t cap);

/* On the host task, for a bonded, encrypted central (its identity address): the enrolment rules of advp_enroll.h,
 * with the list saved and a phone dropped from it unpaired. */
advp_peer_t advp_trust_peer(const ble_addr_t *addr, bool subscribed);
/* No phone is enrolled yet, or the window is open. */
bool advp_trust_enrolment_possible(void);
