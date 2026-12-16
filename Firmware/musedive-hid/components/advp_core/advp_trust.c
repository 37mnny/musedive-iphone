/* The bond store's overflow policy (advp_store_status) started from the Muse Gadget SDK
 * (esp32/components/muse_gadget_ble/mg_hogp.c, commit 6a1630e), Copyright (c) Meta Platforms, Inc. and
 * affiliates. Licensed under the Apache License, Version 2.0. Modified for MuseDive. */

#include "advp.h"
#include "advp_enroll.h"
#include "advp_internal.h"

#include <string.h>

#include "esp_log.h"
#include "esp_system.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "host/ble_gap.h"
#include "host/ble_hs.h"
#include "host/ble_store.h"
#include "nimble/nimble_npl.h"
#include "nimble/nimble_port.h"
#include "nvs.h"
#include "sdkconfig.h"

static const char *TAG = "advp.trust";

#define NVS_NS "advp"

_Static_assert(sizeof(advp_peer_id_t) == sizeof(ble_addr_t), "the phone list in NVS is a ble_addr_t array");

/* The window is opened from the button and console tasks; everything else runs on the host task. */
static advp_enroll_t s_enroll;
static portMUX_TYPE s_enroll_lock = portMUX_INITIALIZER_UNLOCKED;
static bool s_phones_loaded;

static void load_phones(void)
{
    if (s_phones_loaded) return;
    s_phones_loaded = true;
    nvs_handle_t h;
    if (nvs_open(NVS_NS, NVS_READONLY, &h) != ESP_OK) return;
    size_t len = sizeof(s_enroll.phones);
    if (nvs_get_blob(h, "phones", s_enroll.phones, &len) == ESP_OK) s_enroll.count = (int)(len / sizeof(s_enroll.phones[0]));
    nvs_close(h);
}

static void save_phones(void)
{
    nvs_handle_t h;
    if (nvs_open(NVS_NS, NVS_READWRITE, &h) != ESP_OK) return;
    if (nvs_set_blob(h, "phones", s_enroll.phones, (size_t)s_enroll.count * sizeof(s_enroll.phones[0])) == ESP_OK) nvs_commit(h);
    nvs_close(h);
}

static advp_peer_id_t id_of(const ble_addr_t *addr)
{
    advp_peer_id_t id;
    memcpy(&id, addr, sizeof(id));
    return id;
}

static ble_addr_t addr_of(const advp_peer_id_t *id)
{
    ble_addr_t addr;
    memcpy(&addr, id, sizeof(addr));
    return addr;
}

advp_peer_t advp_trust_peer(const ble_addr_t *addr, bool subscribed)
{
    load_phones();
    advp_peer_id_t id = id_of(addr);
    taskENTER_CRITICAL(&s_enroll_lock);
    advp_check_t r = advp_enroll_check_peer(&s_enroll, &id, subscribed, esp_timer_get_time());
    taskEXIT_CRITICAL(&s_enroll_lock);
    if (r.peer == ADVP_PEER_ENROLLED) {
        save_phones();
        ESP_LOGI(TAG, "phone enrolled (%d known)", s_enroll.count);
    }
    if (r.dropped) {
        /* Usually gone already: the store made room for the new bond with advp_store_status(). */
        ble_addr_t old = addr_of(&r.dropped_id);
        int rc = ble_gap_unpair(&old);
        ESP_LOGI(TAG, "the oldest phone made room (its bond: rc=%d)", rc);
    }
    return r.peer;
}

bool advp_trust_enrolment_possible(void)
{
    load_phones();
    taskENTER_CRITICAL(&s_enroll_lock);
    bool possible = advp_enroll_possible(&s_enroll, esp_timer_get_time());
    taskEXIT_CRITICAL(&s_enroll_lock);
    return possible;
}

unsigned advp_enroll_open(unsigned seconds)
{
    taskENTER_CRITICAL(&s_enroll_lock);
    unsigned opened = advp_enroll_open_window(&s_enroll, esp_timer_get_time(), seconds);
    taskEXIT_CRITICAL(&s_enroll_lock);
    ESP_LOGI(TAG, "enrolment window open for %u s", opened);
    return opened;
}

unsigned advp_enroll_left(void)
{
    taskENTER_CRITICAL(&s_enroll_lock);
    unsigned left = advp_enroll_window_left(&s_enroll, esp_timer_get_time());
    taskEXIT_CRITICAL(&s_enroll_lock);
    return left;
}

/* NimBLE's default overflow policy unpairs the store's oldest bond, which is neither the oldest enrolled phone
 * (a phone that pairs again moves to the store's end) nor safe from a stranger pairing outside the window. */
static int make_room(const ble_addr_t *writer)
{
    ble_addr_t bonded_addrs[CONFIG_BT_NIMBLE_MAX_BONDS];
    advp_peer_id_t bonded[CONFIG_BT_NIMBLE_MAX_BONDS];
    int n = 0;
    if (ble_store_util_bonded_peers(bonded_addrs, &n, CONFIG_BT_NIMBLE_MAX_BONDS) != 0) return BLE_HS_ESTORE_CAP;
    for (int i = 0; i < n; i++) bonded[i] = id_of(&bonded_addrs[i]);
    load_phones();
    advp_peer_id_t w = id_of(writer), drop;
    taskENTER_CRITICAL(&s_enroll_lock);
    bool found = advp_enroll_bond_to_drop(&s_enroll, bonded, n, &w, esp_timer_get_time(), &drop);
    taskEXIT_CRITICAL(&s_enroll_lock);
    if (!found) {
        ESP_LOGW(TAG, "bond store full and no bond to spare: not stored");
        return BLE_HS_ESTORE_CAP;
    }
    ble_addr_t addr = addr_of(&drop);
    ESP_LOGW(TAG, "bond store full: dropping one bond to make room");
    return ble_gap_unpair(&addr);
}

int advp_store_status(struct ble_store_status_event *ev, void *arg)
{
    if (ev->event_code != BLE_STORE_EVENT_OVERFLOW) return ble_store_util_status_rr(ev, arg);
    switch (ev->overflow.obj_type) {
    case BLE_STORE_OBJ_TYPE_PEER_ADDR:
        /* NimBLE keeps a peer-address record beside each bond. When those are full, the default unpairs the
         * oldest bond, which with one bond is the phone that has just paired: its link drops right after bonding
         * and every reconnection fails encryption. The record only serves ble_gap_unpair() with a random
         * address, so the bond is kept without it. */
        ESP_LOGW(TAG, "bond store: no room for the phone's address record; keeping the bond without it");
        return BLE_HS_ESTORE_CAP;
    case BLE_STORE_OBJ_TYPE_OUR_SEC:
    case BLE_STORE_OBJ_TYPE_PEER_SEC:
        return make_room(&ev->overflow.value->sec.peer_addr);
    case BLE_STORE_OBJ_TYPE_CCCD:
        return make_room(&ev->overflow.value->cccd.peer_addr);
    default:
        return ble_store_util_status_rr(ev, arg);
    }
}

static void forget_on_host(struct ble_npl_event *ev)
{
    (void)ev;
    int rc = ble_store_clear();
    nvs_handle_t h;
    if (nvs_open(NVS_NS, NVS_READWRITE, &h) == ESP_OK) {
        nvs_erase_all(h);
        nvs_commit(h);
        nvs_close(h);
    }
    ESP_LOGW(TAG, "forgot every phone (bond store rc=%d); restarting", rc);
    vTaskDelay(pdMS_TO_TICKS(100));   /* lets the log line out */
    esp_restart();
}

void advp_forget_all(void)
{
    /* On the host task, so the bond store is not changed under a pairing in progress. */
    static struct ble_npl_event ev;
    static bool posted;
    if (posted) return;
    posted = true;
    ble_npl_event_init(&ev, forget_on_host, NULL);
    ble_npl_eventq_put(nimble_port_get_dflt_eventq(), &ev);
}
