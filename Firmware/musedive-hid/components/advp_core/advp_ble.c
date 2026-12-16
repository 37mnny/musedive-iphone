/* GATT/HID service layout modeled on the Muse Gadget SDK (esp32/components/muse_gadget_ble/mg_hogp.c,
 * commit 6a1630e), Copyright (c) Meta Platforms, Inc. and affiliates. Licensed under the Apache License,
 * Version 2.0. Modified for AgentFlick. */

#include "advp.h"
#include "advp_enroll.h"
#include "advp_internal.h"
#include "advp_status.h"

#include <string.h>

#include "esp_app_desc.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "host/ble_gap.h"
#include "host/ble_hs.h"
#include "nimble/nimble_npl.h"
#include "nimble/nimble_port.h"
#include "sdkconfig.h"

static const char *TAG = "advp.ble";

static uint16_t s_conn = BLE_HS_CONN_HANDLE_NONE;
static uint16_t s_mtu = 23;
static bool s_reply_sub, s_status_sub, s_in_sub[REPORT_CONSUMER + 1];
static bool s_encrypted, s_bonded, s_peer_is_phone;
/* A refused central's bond, dropped once its link is down: dropped earlier, the subscriptions it still writes
 * would be stored again for a peer with no bond. */
static bool s_unpair_on_disconnect;
static ble_addr_t s_unpair_addr;
static struct ble_npl_callout s_untrusted_timer;

/* ---- Weak defaults for the board around the core ---- */

__attribute__((weak)) const char *advp_board_id(void) { return CONFIG_IDF_TARGET; }
__attribute__((weak)) const char *advp_muse_state(void) { return "app"; }
__attribute__((weak)) const char *advp_status_job(void) { return ""; }
__attribute__((weak)) void advp_job_tick(void) {}
__attribute__((weak)) void advp_job_link_ready(void) {}

/* ---- Who is on the link: only an enrolled phone gets reports and the command link ---- */

static void refuse(const struct ble_gap_conn_desc *d)
{
    if (s_unpair_on_disconnect) return;
    s_unpair_on_disconnect = true;
    s_unpair_addr = d->peer_id_addr;
    ESP_LOGW(TAG, "a central bonded but cannot enrol now: dropping its bond and link");
    ble_gap_terminate(s_conn, BLE_ERR_REM_USER_CONN_TERM);
}

static void note_peer(void)
{
    struct ble_gap_conn_desc d;
    s_encrypted = s_bonded = s_peer_is_phone = false;
    if (s_conn == BLE_HS_CONN_HANDLE_NONE || ble_gap_conn_find(s_conn, &d) != 0) return;
    s_encrypted = d.sec_state.encrypted;
    s_bonded = d.sec_state.bonded;
    if (!s_encrypted || !s_bonded) return;
    advp_peer_t peer = advp_trust_peer(&d.peer_id_addr, s_reply_sub || s_status_sub || s_in_sub[REPORT_MOUSE]);
    s_peer_is_phone = peer == ADVP_PEER_PHONE || peer == ADVP_PEER_ENROLLED;
    if (peer == ADVP_PEER_REFUSED) refuse(&d);
}

static void check_untrusted_link(struct ble_npl_event *ev)
{
    (void)ev;
    if (s_conn == BLE_HS_CONN_HANDLE_NONE) return;
    note_peer();
    if (advp_trusted(s_conn)) return;
    if (advp_trust_enrolment_possible()) {
        ble_npl_callout_reset(&s_untrusted_timer, ble_npl_time_ms_to_ticks32(ADVP_UNTRUSTED_LINK_S * 1000));
        return;
    }
    ESP_LOGW(TAG, "a central that is not an enrolled phone held the link for %d s: dropping it", ADVP_UNTRUSTED_LINK_S);
    ble_gap_terminate(s_conn, BLE_ERR_REM_USER_CONN_TERM);
}

bool advp_trusted(uint16_t conn)
{
    return conn == s_conn && conn != BLE_HS_CONN_HANDLE_NONE && s_encrypted && s_bonded && s_peer_is_phone;
}

void advp_link(advp_link_t *out)
{
    out->connected = s_conn != BLE_HS_CONN_HANDLE_NONE;
    out->encrypted = s_encrypted;
    out->bonded = s_bonded;
    out->app = advp_trusted(s_conn) && s_reply_sub;
    out->hid = advp_trusted(s_conn) && s_in_sub[REPORT_MOUSE];
    out->mtu = s_mtu;
}

/* ---- Notifications ---- */

static bool notify(uint16_t handle, const void *data, size_t len)
{
    if (s_conn == BLE_HS_CONN_HANDLE_NONE || len + 3 > s_mtu) return false;
    struct os_mbuf *om = ble_hs_mbuf_from_flat(data, (uint16_t)len);
    return om && ble_gatts_notify_custom(s_conn, handle, om) == 0;
}

bool advp_notify_line(const char *line)
{
    return advp_trusted(s_conn) && s_reply_sub && notify(advp_handles.reply, line, strlen(line));
}

static bool hid_send(uint8_t report, const void *data, size_t len)
{
    return advp_trusted(s_conn) && s_in_sub[report] && notify(advp_handles.input[report], data, len);
}

bool advp_hid_mouse(uint8_t buttons, int8_t dx, int8_t dy, int8_t wheel, int8_t pan)
{
    uint8_t r[5] = { buttons, (uint8_t)dx, (uint8_t)dy, (uint8_t)wheel, (uint8_t)pan };
    return hid_send(REPORT_MOUSE, r, sizeof(r));
}

bool advp_hid_keyboard(uint8_t modifiers, const uint8_t keys[6])
{
    uint8_t r[8] = { modifiers, 0 };
    memcpy(r + 2, keys, 6);
    return hid_send(REPORT_KEYBOARD, r, sizeof(r));
}

bool advp_hid_consumer(uint16_t usage)
{
    uint8_t r[2] = { (uint8_t)usage, (uint8_t)(usage >> 8) };
    return hid_send(REPORT_CONSUMER, r, sizeof(r));
}

/* ---- Status: what the app's readiness gate reads ("hid":"ok") ---- */

int advp_status_now(char *out, size_t cap)
{
    advp_link_t link;
    advp_link(&link);
    advp_status_t s = {
        .fw = esp_app_get_description()->version,
        .board = advp_board_id(),
        .muse = advp_muse_state(),
        .job = advp_status_job(),
        .up_ms = esp_timer_get_time() / 1000,
        .hid = link.hid,
        .mtu = s_mtu,
    };
    return advp_status_json(&s, out, cap);
}

static void every_second(void *arg)
{
    (void)arg;
    advp_job_tick();
    if (advp_trusted(s_conn) && s_status_sub) {
        char json[ADVP_STATUS_MAX];
        int n = advp_status_now(json, sizeof(json));
        if (n > 0 && n < (int)sizeof(json)) notify(advp_handles.status, json, (size_t)n);
    }
}

/* ---- What the host calls ---- */

void advp_configure_host(void)
{
    /* Bonds with both sides' identity keys: an iPhone reconnects from a private address, and only its IRK
     * finds the bond again. The pairing method is left to the host (Just Works in musedive_host.c). */
    ble_hs_cfg.sm_bonding = 1;
    ble_hs_cfg.sm_sc = 1;
    ble_hs_cfg.sm_our_key_dist |= BLE_SM_PAIR_KEY_DIST_ENC | BLE_SM_PAIR_KEY_DIST_ID;
    ble_hs_cfg.sm_their_key_dist |= BLE_SM_PAIR_KEY_DIST_ENC | BLE_SM_PAIR_KEY_DIST_ID;
    ble_npl_callout_init(&s_untrusted_timer, nimble_port_get_dflt_eventq(), check_untrusted_link, NULL);
    advp_cmd_start();
    static esp_timer_handle_t timer;
    if (!timer) {
        const esp_timer_create_args_t args = { .callback = every_second, .name = "advp" };
        if (esp_timer_create(&args, &timer) == ESP_OK) esp_timer_start_periodic(timer, 1000000);
    }
}

static void forget_link_state(void)
{
    s_reply_sub = s_status_sub = false;
    memset(s_in_sub, 0, sizeof(s_in_sub));
}

/* One link at a time (CONFIG_BT_NIMBLE_MAX_CONNECTIONS=1): events for any other handle are ignored, so they
 * can never take over or blank the phone's link state. The host advertises again on every disconnect. */
int advp_gap_event(struct ble_gap_event *ev)
{
    switch (ev->type) {
    case BLE_GAP_EVENT_CONNECT:
        if (ev->connect.status == 0 && s_conn == BLE_HS_CONN_HANDLE_NONE) {
            s_conn = ev->connect.conn_handle;
            s_mtu = 23;
            forget_link_state();
            note_peer();
            ble_npl_callout_reset(&s_untrusted_timer, ble_npl_time_ms_to_ticks32(ADVP_UNTRUSTED_LINK_S * 1000));
        }
        break;
    case BLE_GAP_EVENT_DISCONNECT:
        if (ev->disconnect.conn.conn_handle == s_conn) {
            s_conn = BLE_HS_CONN_HANDLE_NONE;
            ble_npl_callout_stop(&s_untrusted_timer);
            forget_link_state();
            note_peer();
            if (s_unpair_on_disconnect) {
                s_unpair_on_disconnect = false;
                ble_gap_unpair(&s_unpair_addr);
            }
        }
        break;
    case BLE_GAP_EVENT_ENC_CHANGE:
        note_peer();
        if (advp_trusted(s_conn) && s_reply_sub) advp_job_link_ready();
        break;
    case BLE_GAP_EVENT_MTU:
        if (ev->mtu.conn_handle == s_conn) s_mtu = ev->mtu.value;
        break;
    case BLE_GAP_EVENT_SUBSCRIBE:
        if (ev->subscribe.conn_handle != s_conn) break;
        if (ev->subscribe.attr_handle == advp_handles.reply) s_reply_sub = ev->subscribe.cur_notify;
        if (ev->subscribe.attr_handle == advp_handles.status) s_status_sub = ev->subscribe.cur_notify;
        for (int id = REPORT_MOUSE; id <= REPORT_CONSUMER; id++) {
            if (ev->subscribe.attr_handle == advp_handles.input[id]) s_in_sub[id] = ev->subscribe.cur_notify;
        }
        note_peer();
        if (advp_trusted(s_conn) && s_reply_sub) advp_job_link_ready();
        break;
    default:
        break;
    }
    return 0;
}
