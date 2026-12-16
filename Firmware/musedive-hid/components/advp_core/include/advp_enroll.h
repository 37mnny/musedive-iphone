#pragma once

/* Which bonded centrals may drive the phone, and which bonds the board keeps: pure state, no Bluetooth or storage,
 * so it runs in host tests. */

#include <stdbool.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define ADVP_PHONES_MAX 4
#define ADVP_ENROLL_DEFAULT_S 60
#define ADVP_ENROLL_MAX_S 120

/* The same 7 bytes as NimBLE's ble_addr_t, so the list in NVS stays the Stack-chan build's format. */
typedef struct {
    uint8_t type;
    uint8_t val[6];
} advp_peer_id_t;

typedef struct {
    advp_peer_id_t phones[ADVP_PHONES_MAX];   /* oldest first */
    int count;
    int64_t window_until_us;
} advp_enroll_t;

typedef enum {
    ADVP_PEER_STRANGER = 0,   /* not enrolled, but may still be: gets no reports, no replies and "{}" for the status */
    ADVP_PEER_REFUSED,        /* can't be enrolled now: the caller drops its bond and the link */
    ADVP_PEER_PHONE,          /* enrolled before */
    ADVP_PEER_ENROLLED,       /* enrolled just now: the caller saves the list */
} advp_peer_t;

typedef struct {
    advp_peer_t peer;
    bool dropped;                /* the list was full: dropped_id, the oldest phone, left it, and its bond goes too */
    advp_peer_id_t dropped_id;
} advp_check_t;

/* The optional argument of "enroll.open" and ">enroll": "" means ADVP_ENROLL_DEFAULT_S, else a whole number from
 * 1 to ADVP_ENROLL_MAX_S. False for anything else. */
bool advp_enroll_parse_seconds(const char *text, unsigned *seconds);
/* Opens the window for min(seconds, ADVP_ENROLL_MAX_S) from now and returns that number; 0 closes it. */
unsigned advp_enroll_open_window(advp_enroll_t *e, int64_t now_us, unsigned seconds);
/* Whole seconds left in the window, rounded up; 0 when closed. */
unsigned advp_enroll_window_left(const advp_enroll_t *e, int64_t now_us);
/* A new phone may enrol now: none is enrolled yet, or the window is open. */
bool advp_enroll_possible(const advp_enroll_t *e, int64_t now_us);
/* A bonded, encrypted central. A known phone is ADVP_PEER_PHONE. Anyone else is ADVP_PEER_REFUSED unless
 * advp_enroll_possible(); then it is enrolled once it has subscribed to something (ADVP_PEER_STRANGER until then).
 * One phone per opening: the window closes on that enrolment. With ADVP_PHONES_MAX phones the oldest makes room. */
advp_check_t advp_enroll_check_peer(advp_enroll_t *e, const advp_peer_id_t *peer, bool subscribed, int64_t now_us);
/* The bond store is full and `writer` needs room. Picks from `bonded` (the store's centrals, oldest first) the
 * oldest that is not enrolled; else, while `writer` may enrol, the oldest enrolled phone, the one its enrolment
 * will drop. False: no bond can be spared, so no enrolled phone ever loses its bond to a stranger. */
bool advp_enroll_bond_to_drop(const advp_enroll_t *e, const advp_peer_id_t *bonded, int n_bonded,
                              const advp_peer_id_t *writer, int64_t now_us, advp_peer_id_t *drop);

#ifdef __cplusplus
}
#endif
