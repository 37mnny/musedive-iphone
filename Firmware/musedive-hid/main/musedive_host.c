/* Taking a repeated pairing (BLE_GAP_EVENT_REPEAT_PAIRING) follows the Muse Gadget SDK
 * (esp32/components/muse_gadget_ble/mg_hogp.c, commit 6a1630e), Copyright (c) Meta Platforms, Inc. and
 * affiliates. Licensed under the Apache License, Version 2.0. Modified for MuseDive. */

#include "musedive.h"

#include <string.h>

#include "advp.h"
#include "esp_log.h"
#include "host/ble_hs.h"
#include "host/util/util.h"
#include "nimble/nimble_port.h"
#include "nimble/nimble_port_freertos.h"
#include "services/gap/ble_svc_gap.h"
#include "services/gatt/ble_svc_gatt.h"

static const char *TAG = "musedive.host";

void ble_store_config_init(void);

static uint8_t s_own_addr_type;
static int gap_event(struct ble_gap_event *ev, void *arg);

/* Flags, HID 0x1812, the AdvLink UUID and the appearance take 29 of the 31 bytes; the name goes in the scan
 * response. */
static void advertise(void)
{
    struct ble_hs_adv_fields f = { 0 };
    f.flags = BLE_HS_ADV_F_DISC_GEN | BLE_HS_ADV_F_BREDR_UNSUP;
    ble_uuid16_t hid = BLE_UUID16_INIT(0x1812);
    f.uuids16 = &hid;
    f.num_uuids16 = 1;
    ble_uuid128_t svc = { .u.type = BLE_UUID_TYPE_128 };
    memcpy(svc.value, advp_adv_uuid128(), sizeof(svc.value));
    f.uuids128 = &svc;
    f.num_uuids128 = 1;
    f.appearance = ADVP_APPEARANCE;
    f.appearance_is_present = 1;
    int rc = ble_gap_adv_set_fields(&f);

    struct ble_hs_adv_fields rsp = { 0 };
    const char *name = ble_svc_gap_device_name();
    rsp.name = (const uint8_t *)name;
    rsp.name_len = (uint8_t)strlen(name);
    rsp.name_is_complete = 1;
    if (rc == 0) rc = ble_gap_adv_rsp_set_fields(&rsp);

    struct ble_gap_adv_params p = { .conn_mode = BLE_GAP_CONN_MODE_UND, .disc_mode = BLE_GAP_DISC_MODE_GEN };
    if (rc == 0) rc = ble_gap_adv_start(s_own_addr_type, NULL, BLE_HS_FOREVER, &p, gap_event, NULL);
    if (rc != 0 && rc != BLE_HS_EALREADY) ESP_LOGE(TAG, "advertising failed: %d", rc);
}

static int gap_event(struct ble_gap_event *ev, void *arg)
{
    (void)arg;
    if (ev->type == BLE_GAP_EVENT_REPEAT_PAIRING) {
        /* The phone forgot the board ("Forget This Device") and pairs again: drop the old bond, take the new. */
        struct ble_gap_conn_desc d;
        if (ble_gap_conn_find(ev->repeat_pairing.conn_handle, &d) == 0) ble_store_util_delete_peer(&d.peer_id_addr);
        return BLE_GAP_REPEAT_PAIRING_RETRY;
    }
    int rc = advp_gap_event(ev);
    if (ev->type == BLE_GAP_EVENT_DISCONNECT || (ev->type == BLE_GAP_EVENT_CONNECT && ev->connect.status != 0)) {
        advertise();
    }
    return rc;
}

static void on_sync(void)
{
    int rc = ble_hs_util_ensure_addr(0);
    if (rc == 0) rc = ble_hs_id_infer_auto(0, &s_own_addr_type);
    if (rc != 0) {
        ESP_LOGE(TAG, "no usable Bluetooth address: %d", rc);
        return;
    }
    advertise();
}

static void on_reset(int reason)
{
    ESP_LOGW(TAG, "host reset: %d", reason);
}

static void host_task(void *arg)
{
    (void)arg;
    nimble_port_run();
    nimble_port_freertos_deinit();
}

void musedive_host_start(void)
{
    ESP_ERROR_CHECK(nimble_port_init());
    ble_svc_gap_init();
    ble_svc_gatt_init();
    ble_svc_gap_device_appearance_set(ADVP_APPEARANCE);
    const struct ble_gatt_svc_def *svcs = advp_services();
    ESP_ERROR_CHECK(ble_gatts_count_cfg(svcs));
    ESP_ERROR_CHECK(ble_gatts_add_svcs(svcs));
    /* Just Works: the board has no display or keypad, and a HID host only needs a bonded, encrypted link. */
    ble_hs_cfg.sm_io_cap = BLE_SM_IO_CAP_NO_IO;
    advp_configure_host();
    ble_hs_cfg.sync_cb = on_sync;
    ble_hs_cfg.reset_cb = on_reset;
    ble_hs_cfg.store_status_cb = advp_store_status;
    ble_store_config_init();
    nimble_port_freertos_init(host_task);
}
