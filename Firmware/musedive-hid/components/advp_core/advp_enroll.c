#include "advp_enroll.h"

#include <stdlib.h>
#include <string.h>

bool advp_enroll_parse_seconds(const char *text, unsigned *seconds)
{
    if (!text[0]) {
        *seconds = ADVP_ENROLL_DEFAULT_S;
        return true;
    }
    if (text[0] < '0' || text[0] > '9') return false;
    char *end;
    long value = strtol(text, &end, 10);
    if (*end || value < 1 || value > ADVP_ENROLL_MAX_S) return false;
    *seconds = (unsigned)value;
    return true;
}

unsigned advp_enroll_open_window(advp_enroll_t *e, int64_t now_us, unsigned seconds)
{
    if (seconds > ADVP_ENROLL_MAX_S) seconds = ADVP_ENROLL_MAX_S;
    e->window_until_us = seconds ? now_us + (int64_t)seconds * 1000000 : 0;
    return seconds;
}

unsigned advp_enroll_window_left(const advp_enroll_t *e, int64_t now_us)
{
    if (!e->window_until_us || now_us >= e->window_until_us) return 0;
    return (unsigned)((e->window_until_us - now_us + 999999) / 1000000);
}

bool advp_enroll_possible(const advp_enroll_t *e, int64_t now_us)
{
    return e->count == 0 || advp_enroll_window_left(e, now_us) > 0;
}

static bool same(const advp_peer_id_t *a, const advp_peer_id_t *b)
{
    return memcmp(a, b, sizeof(*a)) == 0;
}

static bool known(const advp_enroll_t *e, const advp_peer_id_t *peer)
{
    for (int i = 0; i < e->count; i++) {
        if (same(&e->phones[i], peer)) return true;
    }
    return false;
}

advp_check_t advp_enroll_check_peer(advp_enroll_t *e, const advp_peer_id_t *peer, bool subscribed, int64_t now_us)
{
    advp_check_t r = { .peer = ADVP_PEER_PHONE };
    if (known(e, peer)) return r;
    r.peer = advp_enroll_possible(e, now_us) ? ADVP_PEER_STRANGER : ADVP_PEER_REFUSED;
    if (r.peer == ADVP_PEER_REFUSED || !subscribed) return r;
    if (e->count == ADVP_PHONES_MAX) {
        r.dropped = true;
        r.dropped_id = e->phones[0];
        memmove(e->phones, e->phones + 1, --e->count * sizeof(e->phones[0]));
    }
    e->phones[e->count++] = *peer;
    e->window_until_us = 0;
    r.peer = ADVP_PEER_ENROLLED;
    return r;
}

static bool bonded_has(const advp_peer_id_t *bonded, int n, const advp_peer_id_t *peer)
{
    for (int i = 0; i < n; i++) {
        if (same(&bonded[i], peer)) return true;
    }
    return false;
}

bool advp_enroll_bond_to_drop(const advp_enroll_t *e, const advp_peer_id_t *bonded, int n_bonded,
                              const advp_peer_id_t *writer, int64_t now_us, advp_peer_id_t *drop)
{
    for (int i = 0; i < n_bonded; i++) {
        if (!known(e, &bonded[i]) && !same(&bonded[i], writer)) {
            *drop = bonded[i];
            return true;
        }
    }
    if (known(e, writer) || !advp_enroll_possible(e, now_us)) return false;
    for (int i = 0; i < e->count; i++) {
        if (bonded_has(bonded, n_bonded, &e->phones[i])) {
            *drop = e->phones[i];
            return true;
        }
    }
    return false;
}
