/* Line format (">word" in, "@word answer" out) and the USB-Serial-JTAG start-up follow the Muse Gadget SDK's
 * console (esp32/main/sdk_token_console.c, commit 6a1630e), Copyright (c) Meta Platforms, Inc. and affiliates.
 * Licensed under the Apache License, Version 2.0. Modified for MuseDive. The SDK's browser installer reads
 * "@version" back the same way. */

#include "musedive.h"

#include <stdio.h>
#include <string.h>

#include "advp.h"
#include "advp_enroll.h"
#include "driver/uart.h"
#include "driver/uart_vfs.h"
#include "esp_app_desc.h"
#include "esp_log.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"
#include "soc/soc_caps.h"

#define USJ_CONSOLE \
    (SOC_USB_SERIAL_JTAG_SUPPORTED && (CONFIG_ESP_CONSOLE_USB_SERIAL_JTAG || CONFIG_ESP_CONSOLE_SECONDARY_USB_SERIAL_JTAG))
#if USJ_CONSOLE
#include "driver/usb_serial_jtag.h"
#include "hal/usb_serial_jtag_ll.h"
#endif

static const char *TAG = "musedive.console";

#define CONSOLE_LINE_MAX 64
#define RX_BUFFER 256   /* the UART driver wants more than its 128-byte hardware FIFO */

/* ">enroll [SECONDS]": someone at the USB port has the board in hand, as with the BOOT button. */
static void enroll(const char *arg)
{
    unsigned seconds;
    if (arg[0] && arg[0] != ' ') return;
    if (advp_enroll_parse_seconds(arg[0] ? arg + 1 : arg, &seconds)) printf("@enroll open %u\n", advp_enroll_open(seconds));
    else printf("@enroll error usage: >enroll [SECONDS] (1-%d)\n", ADVP_ENROLL_MAX_S);
}

static void run_line(const char *line)
{
    if (strcmp(line, "version") == 0) {
        printf("@version %s\n", esp_app_get_description()->version);
    } else if (strncmp(line, "enroll", 6) == 0) {
        enroll(line + 6);
    }
    fflush(stdout);
}

typedef struct {
    char buf[CONSOLE_LINE_MAX];
    size_t len;
    bool overflow;
} line_reader_t;

/* Only lines starting with '>' are commands; lines longer than CONSOLE_LINE_MAX are dropped whole. */
static void feed(line_reader_t *r, char c)
{
    if (c == '\r') return;
    if (c != '\n') {
        if (r->len < sizeof(r->buf) - 1) r->buf[r->len++] = c;
        else r->overflow = true;
        return;
    }
    r->buf[r->len] = '\0';
    if (!r->overflow && r->buf[0] == '>') run_line(r->buf + 1);
    r->len = 0;
    r->overflow = false;
}

#if CONFIG_ESP_CONSOLE_UART
static void uart_task(void *arg)
{
    (void)arg;
    line_reader_t r = { 0 };
    for (;;) {
        uint8_t c;
        if (uart_read_bytes(CONFIG_ESP_CONSOLE_UART_NUM, &c, 1, portMAX_DELAY) == 1) feed(&r, (char)c);
    }
}
#endif

#if USJ_CONSOLE
static void usj_task(void *arg)
{
    (void)arg;
    line_reader_t r = { 0 };
    for (;;) {
        uint8_t c;
        if (usb_serial_jtag_read_bytes(&c, 1, portMAX_DELAY) == 1) feed(&r, (char)c);
    }
}
#endif

void musedive_console_start(void)
{
#if CONFIG_ESP_CONSOLE_UART
    /* With the driver installed the log goes through it too, so an answer never lands inside a log line. */
    if (uart_driver_install(CONFIG_ESP_CONSOLE_UART_NUM, RX_BUFFER, 0, 0, NULL, 0) == ESP_OK) {
        uart_vfs_dev_use_driver(CONFIG_ESP_CONSOLE_UART_NUM);
        xTaskCreate(uart_task, "console_uart", 3072, NULL, 3, NULL);
    } else {
        ESP_LOGW(TAG, "no console UART driver: >version is not answered there");
    }
#endif
#if USJ_CONSOLE
    /* Firmware flashed before this one can leave the port's interrupts on, and they outlast a reset; one the
     * driver does not handle would fire without end and stop the boot. The driver turns on the ones it uses. */
    usb_serial_jtag_ll_disable_intr_mask(USB_SERIAL_JTAG_LL_INTR_MASK);
    usb_serial_jtag_driver_config_t cfg = USB_SERIAL_JTAG_DRIVER_CONFIG_DEFAULT();
    cfg.rx_buffer_size = RX_BUFFER;
    if (usb_serial_jtag_driver_install(&cfg) == ESP_OK) {
        xTaskCreate(usj_task, "console_usj", 3072, NULL, 3, NULL);
    } else {
        ESP_LOGW(TAG, "no USB Serial/JTAG driver: >version is not answered there");
    }
#endif
}
