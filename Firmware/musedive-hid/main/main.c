#include "musedive.h"

#include "advp.h"
#include "esp_app_desc.h"
#include "esp_log.h"
#include "nvs_flash.h"

static const char *TAG = "musedive";

void app_main(void)
{
    esp_err_t e = nvs_flash_init();
    if (e == ESP_ERR_NVS_NO_FREE_PAGES || e == ESP_ERR_NVS_NEW_VERSION_FOUND) {
        ESP_ERROR_CHECK(nvs_flash_erase());
        e = nvs_flash_init();
    }
    ESP_ERROR_CHECK(e);
    ESP_LOGI(TAG, "MuseDive HID %s, board %s", esp_app_get_description()->version, advp_board_id());
    musedive_console_start();
    musedive_host_start();
    musedive_board_start();
}
