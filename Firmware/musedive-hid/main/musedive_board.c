#include "musedive.h"

#include <stdbool.h>
#include <stdint.h>

#include "advp.h"
#include "advp_enroll.h"
#include "driver/gpio.h"
#include "esp_log.h"
#include "esp_timer.h"
#include "freertos/FreeRTOS.h"
#include "freertos/task.h"
#include "sdkconfig.h"

static const char *TAG = "musedive.board";

#define TICK_MS 50
#define RELEASE_READS 3        /* 150 ms of high reads before a let-go counts: a bounce or a slipping finger is no let-go */
#define HOLD_ENROLL_MS 3000
#define HOLD_FORGET_MS 10000
#define HOLD_STUCK_MS 20000    /* held longer: a pin kept low by something else (a USB-serial adapter's DTR), not a hand */

_Static_assert(sizeof(CONFIG_MUSEDIVE_BOARD_ID) <= 25, "MUSEDIVE_BOARD_ID: at most 24 characters");

static const int BUTTON_GPIO = CONFIG_MUSEDIVE_BUTTON_GPIO, LED_GPIO = CONFIG_MUSEDIVE_LED_GPIO;
static bool s_has_button, s_has_led;

const char *advp_board_id(void)
{
    return CONFIG_MUSEDIVE_BOARD_ID;
}

static uint64_t pin_mask(int gpio)
{
    return gpio >= 0 ? 1ULL << gpio : 0;
}

static bool usable(int gpio)
{
    if (gpio < 0) return false;
    if (GPIO_IS_VALID_GPIO(gpio)) return true;
    ESP_LOGW(TAG, "GPIO%d does not exist on this chip; ignored", gpio);
    return false;
}

static void led_set(bool on)
{
#if CONFIG_MUSEDIVE_LED_ACTIVE_LOW
    on = !on;
#endif
    gpio_set_level(LED_GPIO, on);
}

/* Fast blink: the window for a new phone is open. On: the app is linked. Slow blink: waiting for a phone. */
static bool led_pattern(int64_t now_ms)
{
    if (advp_enroll_left() > 0) return (now_ms / 100) % 2;
    advp_link_t link;
    advp_link(&link);
    if (link.app || link.hid) return true;
    return now_ms % 1000 < 100;
}

/* Let go after 3 to 10 s: opens the window for one new phone. After 10 to 20 s: forgets every phone and restarts.
 * Both happen on the let-go only, so a pin that stays low does nothing. A press counts only after the pin was seen
 * released, so a pin low from power-on (no button, a short) is never one either. */
static void button_step(int64_t now_ms)
{
    static bool armed;
    static int high_reads;
    static int64_t down_since = -1, up_since;
    if (gpio_get_level(BUTTON_GPIO) == 0) {
        high_reads = 0;
        if (armed && down_since < 0) down_since = now_ms;
        return;
    }
    if (high_reads == 0) up_since = now_ms;
    if (high_reads < RELEASE_READS) high_reads++;
    if (high_reads < RELEASE_READS) return;
    armed = true;
    if (down_since < 0) return;
    int64_t held = up_since - down_since;
    down_since = -1;
    if (held > HOLD_STUCK_MS) {
        ESP_LOGW(TAG, "button low for %lld s: taken for a held pin, ignored", (long long)(held / 1000));
    } else if (held >= HOLD_FORGET_MS) {
        ESP_LOGW(TAG, "button held %lld s: forgetting every phone", (long long)(held / 1000));
        advp_forget_all();
    } else if (held >= HOLD_ENROLL_MS) {
        advp_enroll_open(ADVP_ENROLL_DEFAULT_S);
    }
}

static void board_task(void *arg)
{
    (void)arg;
    for (;;) {
        int64_t now_ms = esp_timer_get_time() / 1000;
        if (s_has_button) button_step(now_ms);
        if (s_has_led) led_set(led_pattern(now_ms));
        vTaskDelay(pdMS_TO_TICKS(TICK_MS));
    }
}

void musedive_board_start(void)
{
    s_has_button = usable(BUTTON_GPIO);
    s_has_led = usable(LED_GPIO);
    if (!s_has_button && !s_has_led) return;
    if (s_has_button) {
        gpio_config_t in = { .pin_bit_mask = pin_mask(BUTTON_GPIO), .mode = GPIO_MODE_INPUT, .pull_up_en = GPIO_PULLUP_ENABLE };
        ESP_ERROR_CHECK(gpio_config(&in));
    }
    if (s_has_led) {
        gpio_config_t out = { .pin_bit_mask = pin_mask(LED_GPIO), .mode = GPIO_MODE_OUTPUT };
        ESP_ERROR_CHECK(gpio_config(&out));
        led_set(false);
    }
    xTaskCreate(board_task, "musedive_board", 3072, NULL, 3, NULL);
}
