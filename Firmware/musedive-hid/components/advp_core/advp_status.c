#include "advp_status.h"

#include <stdio.h>

static const char *or_empty(const char *s)
{
    return s ? s : "";
}

int advp_status_json(const advp_status_t *s, char *out, size_t cap)
{
    /* The cuts keep the longest line at 176 bytes (host-tests/test_status.c). */
    return snprintf(out, cap,
                    "{\"fw\":\"%.31s\",\"proto\":2,\"board\":\"%.24s\",\"up\":%lld,\"hid\":\"%s\","
                    "\"muse\":\"%.4s\",\"job\":\"%.11s\",\"ble\":{\"mtu\":%u}}",
                    or_empty(s->fw), or_empty(s->board), (long long)s->up_ms, s->hid ? "ok" : "off", or_empty(s->muse),
                    or_empty(s->job), (unsigned)s->mtu);
}
