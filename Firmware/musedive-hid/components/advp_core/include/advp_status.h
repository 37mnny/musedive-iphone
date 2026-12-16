#pragma once

/* The status JSON the app's readiness gate reads ("hid":"ok"): pure, so it runs in host tests. */

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

/* Under this many bytes, so it fits one notification at the 185-byte MTU older iPhones grant. */
#define ADVP_STATUS_MAX 180

typedef struct {
    const char *fw;      /* longer than 31 characters is cut */
    const char *board;   /* longer than 24 characters is cut */
    const char *muse;    /* longer than 4 characters is cut */
    const char *job;     /* longer than 11 characters is cut */
    int64_t up_ms;
    bool hid;
    uint16_t mtu;
} advp_status_t;

/* snprintf's result: the line is usable when 0 < result < cap. */
int advp_status_json(const advp_status_t *s, char *out, size_t cap);

#ifdef __cplusplus
}
#endif
