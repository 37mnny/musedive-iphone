/* GATT/HID service layout modeled on the Muse Gadget SDK (esp32/components/muse_gadget_ble/mg_hogp.c,
 * commit 6a1630e), Copyright (c) Meta Platforms, Inc. and affiliates. Licensed under the Apache License,
 * Version 2.0. Modified for AgentFlick. */

#include "advp.h"
#include "advp_internal.h"

#include <string.h>

#include "host/ble_gatt.h"
#include "host/ble_hs.h"
#include "host/ble_uuid.h"

/* 6e400001-a9e8-4b1b-9c39-6d6f8a3cXXXX, little-endian: the service the MuseDive app already looks for. */
#define ADVP_UUID(x) \
    BLE_UUID128_INIT(x, 0x00, 0x3c, 0x8a, 0x6f, 0x6d, 0x39, 0x9c, 0x1b, 0x4b, 0xe8, 0xa9, 0x01, 0x00, 0x40, 0x6e)
static const ble_uuid128_t SVC_UUID = ADVP_UUID(0x00);
static const ble_uuid128_t CMD_UUID = ADVP_UUID(0x01);
static const ble_uuid128_t REPLY_UUID = ADVP_UUID(0x02);
static const ble_uuid128_t STATUS_UUID = ADVP_UUID(0x03);
static const ble_uuid128_t NET_UUID = ADVP_UUID(0x05);

#define CMD_MAX 510   /* the app's lines are at most this long (one ATT long write) */

/* The descriptor the phone paired against under the earlier firmware (TinyUSB's mouse, keyboard and consumer
 * templates with report ids 1 to 3), byte for byte: iOS keeps the map it read at pairing. */
static const uint8_t REPORT_MAP[] = {
    0x05, 0x01, 0x09, 0x02, 0xA1, 0x01, 0x85, REPORT_MOUSE, 0x09, 0x01, 0xA1, 0x00,
    0x05, 0x09, 0x19, 0x01, 0x29, 0x05, 0x15, 0x00, 0x25, 0x01, 0x95, 0x05, 0x75, 0x01, 0x81, 0x02,
    0x95, 0x01, 0x75, 0x03, 0x81, 0x01,
    0x05, 0x01, 0x09, 0x30, 0x09, 0x31, 0x15, 0x81, 0x25, 0x7F, 0x95, 0x02, 0x75, 0x08, 0x81, 0x06,
    0x09, 0x38, 0x15, 0x81, 0x25, 0x7F, 0x95, 0x01, 0x75, 0x08, 0x81, 0x06,
    0x05, 0x0C, 0x0A, 0x38, 0x02, 0x15, 0x81, 0x25, 0x7F, 0x95, 0x01, 0x75, 0x08, 0x81, 0x06,
    0xC0, 0xC0,
    0x05, 0x01, 0x09, 0x06, 0xA1, 0x01, 0x85, REPORT_KEYBOARD,
    0x05, 0x07, 0x19, 0xE0, 0x29, 0xE7, 0x15, 0x00, 0x25, 0x01, 0x95, 0x08, 0x75, 0x01, 0x81, 0x02,
    0x95, 0x01, 0x75, 0x08, 0x81, 0x01,
    0x05, 0x08, 0x19, 0x01, 0x29, 0x05, 0x95, 0x05, 0x75, 0x01, 0x91, 0x02, 0x95, 0x01, 0x75, 0x03, 0x91, 0x01,
    0x05, 0x07, 0x19, 0x00, 0x2A, 0xFF, 0x00, 0x15, 0x00, 0x26, 0xFF, 0x00, 0x95, 0x06, 0x75, 0x08, 0x81, 0x00,
    0xC0,
    0x05, 0x0C, 0x09, 0x01, 0xA1, 0x01, 0x85, REPORT_CONSUMER,
    0x15, 0x00, 0x26, 0xFF, 0x03, 0x19, 0x00, 0x2A, 0xFF, 0x03, 0x95, 0x01, 0x75, 0x10, 0x81, 0x00,
    0xC0,
};

advp_handles_t advp_handles;
uint8_t advp_keyboard_leds;

const uint8_t *advp_adv_uuid128(void)
{
    return SVC_UUID.value;
}

static int append(struct os_mbuf *om, const void *data, size_t len)
{
    return os_mbuf_append(om, data, (uint16_t)len) == 0 ? 0 : BLE_ATT_ERR_INSUFFICIENT_RES;
}

static int app_access(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    (void)attr;
    const ble_uuid_t *uuid = ctxt->chr->uuid;
    (void)arg;
    if (ble_uuid_cmp(uuid, &CMD_UUID.u) == 0) {
        char line[CMD_MAX + 1];
        uint16_t len = 0;
        if (ble_hs_mbuf_to_flat(ctxt->om, line, CMD_MAX, &len) != 0) return BLE_ATT_ERR_INVALID_ATTR_VALUE_LEN;
        line[len] = '\0';
        /* A link that is not the enrolled phone gets no answer at all, as before: nothing to probe. */
        if (advp_trusted(conn) && len) advp_queue_app_command(line);
        return 0;
    }
    if (ctxt->op == BLE_GATT_ACCESS_OP_WRITE_CHR) return 0;   /* net: nothing to configure */
    if (!advp_trusted(conn)) return append(ctxt->om, "{}", 2);
    if (ble_uuid_cmp(uuid, &STATUS_UUID.u) == 0) {
        char json[200];
        int n = advp_status_now(json, sizeof(json));
        return append(ctxt->om, json, n > 0 && n < (int)sizeof(json) ? (size_t)n : 0);
    }
    static const char net[] = "{\"mode\":\"muse\"}";
    return append(ctxt->om, net, sizeof(net) - 1);
}

typedef struct {
    uint8_t id, type;   /* Report Reference: 1 input, 2 output */
} report_ref_t;
static const report_ref_t REF_MOUSE = { REPORT_MOUSE, 1 }, REF_KEYBOARD = { REPORT_KEYBOARD, 1 },
                          REF_CONSUMER = { REPORT_CONSUMER, 1 }, REF_LEDS = { REPORT_KEYBOARD, 2 };

static int ref_access(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    (void)conn;
    (void)attr;
    return append(ctxt->om, arg, sizeof(report_ref_t));
}

static int report_access(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    (void)conn;
    (void)attr;
    const report_ref_t *ref = arg;
    if (ctxt->op == BLE_GATT_ACCESS_OP_WRITE_CHR) {
        uint16_t len = 0;
        return ble_hs_mbuf_to_flat(ctxt->om, &advp_keyboard_leds, 1, &len) == 0 ? 0 : BLE_ATT_ERR_INVALID_ATTR_VALUE_LEN;
    }
    static const uint8_t zero[8];
    size_t len = ref->type == 2 ? 1 : ref->id == REPORT_MOUSE ? 5 : ref->id == REPORT_KEYBOARD ? 8 : 2;
    return append(ctxt->om, ref->type == 2 ? &advp_keyboard_leds : zero, len);
}

static int hid_access(uint16_t conn, uint16_t attr, struct ble_gatt_access_ctxt *ctxt, void *arg)
{
    (void)conn;
    (void)attr;
    (void)arg;
    if (ctxt->op == BLE_GATT_ACCESS_OP_WRITE_CHR) return 0;   /* suspend, protocol mode: report protocol only */
    switch (ble_uuid_u16(ctxt->chr->uuid)) {
    case 0x2A4A: {
        static const uint8_t info[4] = { 0x11, 0x01, 0x00, 0x03 };   /* HID 1.11, as the earlier firmware */
        return append(ctxt->om, info, sizeof(info));
    }
    case 0x2A4B:
        return append(ctxt->om, REPORT_MAP, sizeof(REPORT_MAP));
    case 0x2A4E: {
        static const uint8_t report_protocol = 1;
        return append(ctxt->om, &report_protocol, 1);
    }
    default:
        return BLE_ATT_ERR_UNLIKELY;
    }
}

#define REPORT_REF(r)                                                                           \
    (struct ble_gatt_dsc_def[])                                                                 \
    {                                                                                           \
        { .uuid = BLE_UUID16_DECLARE(0x2908), .att_flags = BLE_ATT_F_READ, .access_cb = ref_access, \
          .arg = (void *)&(r) },                                                                \
        { 0 },                                                                                  \
    }
#define F_INPUT (BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_READ_ENC | BLE_GATT_CHR_F_NOTIFY)

static const struct ble_gatt_svc_def SERVICES[] = {
    {
        .type = BLE_GATT_SVC_TYPE_PRIMARY,
        .uuid = &SVC_UUID.u,
        .characteristics = (struct ble_gatt_chr_def[]){
            { .uuid = &CMD_UUID.u, .access_cb = app_access,
              .flags = BLE_GATT_CHR_F_WRITE | BLE_GATT_CHR_F_WRITE_NO_RSP | BLE_GATT_CHR_F_WRITE_ENC },
            { .uuid = &REPLY_UUID.u, .access_cb = app_access, .val_handle = &advp_handles.reply,
              .flags = BLE_GATT_CHR_F_NOTIFY },
            { .uuid = &STATUS_UUID.u, .access_cb = app_access, .val_handle = &advp_handles.status,
              .flags = BLE_GATT_CHR_F_NOTIFY | BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_READ_ENC },
            { .uuid = &NET_UUID.u, .access_cb = app_access,
              .flags = BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_READ_ENC | BLE_GATT_CHR_F_WRITE | BLE_GATT_CHR_F_WRITE_ENC },
            { 0 },
        },
    },
    {
        .type = BLE_GATT_SVC_TYPE_PRIMARY,
        .uuid = BLE_UUID16_DECLARE(0x1812),
        .characteristics = (struct ble_gatt_chr_def[]){
            { .uuid = BLE_UUID16_DECLARE(0x2A4A), .access_cb = hid_access, .flags = BLE_GATT_CHR_F_READ },
            { .uuid = BLE_UUID16_DECLARE(0x2A4B), .access_cb = hid_access,
              .flags = BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_READ_ENC },
            { .uuid = BLE_UUID16_DECLARE(0x2A4C), .access_cb = hid_access, .flags = BLE_GATT_CHR_F_WRITE_NO_RSP },
            { .uuid = BLE_UUID16_DECLARE(0x2A4E), .access_cb = hid_access,
              .flags = BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_WRITE_NO_RSP },
            { .uuid = BLE_UUID16_DECLARE(0x2A4D), .access_cb = report_access, .arg = (void *)&REF_MOUSE,
              .flags = F_INPUT, .val_handle = &advp_handles.input[REPORT_MOUSE], .descriptors = REPORT_REF(REF_MOUSE) },
            { .uuid = BLE_UUID16_DECLARE(0x2A4D), .access_cb = report_access, .arg = (void *)&REF_KEYBOARD,
              .flags = F_INPUT, .val_handle = &advp_handles.input[REPORT_KEYBOARD], .descriptors = REPORT_REF(REF_KEYBOARD) },
            { .uuid = BLE_UUID16_DECLARE(0x2A4D), .access_cb = report_access, .arg = (void *)&REF_CONSUMER,
              .flags = F_INPUT, .val_handle = &advp_handles.input[REPORT_CONSUMER], .descriptors = REPORT_REF(REF_CONSUMER) },
            { .uuid = BLE_UUID16_DECLARE(0x2A4D), .access_cb = report_access, .arg = (void *)&REF_LEDS,
              .flags = BLE_GATT_CHR_F_READ | BLE_GATT_CHR_F_READ_ENC | BLE_GATT_CHR_F_WRITE |
                       BLE_GATT_CHR_F_WRITE_NO_RSP | BLE_GATT_CHR_F_WRITE_ENC,
              .descriptors = REPORT_REF(REF_LEDS) },
            { 0 },
        },
    },
    { 0 },
};

const struct ble_gatt_svc_def *advp_services(void)
{
    return SERVICES;
}
