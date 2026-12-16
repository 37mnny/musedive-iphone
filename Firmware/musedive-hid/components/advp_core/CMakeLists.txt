idf_component_register(
    SRCS "advp_ble.c" "advp_trust.c" "advp_gatt.c" "advp_cmd.c" "advp_enroll.c" "advp_status.c"
    INCLUDE_DIRS "include"
    PRIV_REQUIRES bt nvs_flash esp_timer esp_app_format)
