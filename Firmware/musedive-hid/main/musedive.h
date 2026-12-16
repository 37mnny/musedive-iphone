#pragma once

/* NimBLE host with the core's services; advertises whenever no phone is connected (musedive_host.c). */
void musedive_host_start(void);
/* BOOT button and status LED, when the board has them (musedive_board.c). */
void musedive_board_start(void);
/* ">version" and ">enroll" on the UART console and the chip's own USB port (musedive_console.c). */
void musedive_console_start(void);
