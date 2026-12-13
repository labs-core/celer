/**
 * @file      bringup.c
 * @brief     Zynq-7020 platform bring-up self-test and interactive UART echo.
 * @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
 * @author    Manoel Serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#include "application/hook.h"
#include "hal/uart/uart1.h"
#include "hal/pl/pl_probe.h"
#include "types.h"

static void run_pl_selftest(void)
{
    uint32_t identifier  = pl_probe_id();
    uint32_t version     = pl_probe_version();
    uint64_t cycle_start = pl_probe_cycles();
    uint32_t passed      = 1U;

    (void) uart1_puts("\n[celer] Zynq-7020 PlutoSky-R1 bare-metal bringup\n");
    (void) uart1_puts("[pl]    ID      = ");
    uart1_put_hex32(identifier);
    (void) uart1_puts(identifier == CELER_PL_PROBE_MAGIC ? " (OK: CELR)\n" : " (FAIL)\n");
    if (identifier != CELER_PL_PROBE_MAGIC) {
        passed = 0U;
    }

    (void) uart1_puts("[pl]    VERSION = ");
    uart1_put_hex32(version);
    (void) uart1_puts(version == CELER_PL_PROBE_VERSION ? " (OK)\n" : " (FAIL)\n");
    if (version != CELER_PL_PROBE_VERSION) {
        passed = 0U;
    }

    pl_probe_set_scratch(0xDEADBEEFUL);
    uint32_t scratch = pl_probe_get_scratch();
    (void) uart1_puts("[pl]    SCRATCH = ");
    uart1_put_hex32(scratch);
    (void) uart1_puts(scratch == 0xDEADBEEFUL ? " (OK)\n" : " (FAIL)\n");
    if (scratch != 0xDEADBEEFUL) {
        passed = 0U;
    }

    uint32_t xor_result = pl_probe_xor(0xA5A55A5AUL, 0x0F0FF0F0UL);
    (void) uart1_puts("[pl]    XOR     = ");
    uart1_put_hex32(xor_result);
    (void) uart1_puts(xor_result == 0xAAAAAAAAUL ? " (OK)\n" : " (FAIL)\n");
    if (xor_result != 0xAAAAAAAAUL) {
        passed = 0U;
    }

    uint64_t cycle_end = pl_probe_cycles();
    (void) uart1_puts("[pl]    CYCLES  = ");
    uart1_put_hex64(cycle_start);
    (void) uart1_puts(" -> ");
    uart1_put_hex64(cycle_end);
    (void) uart1_puts(cycle_end > cycle_start ? " (OK)\n" : " (FAIL)\n");
    if (cycle_end <= cycle_start) {
        passed = 0U;
    }

    (void) uart1_puts(passed != 0U ? "[celer] PLATFORM SELFTEST: PASS\n" : "[celer] PLATFORM SELFTEST: FAIL\n");
    (void) uart1_puts("[celer] Type keys to echo (press 'r' to re-run test):\n");
}

void hook(void)
{
    if (uart1_init() != CELER_OK) {
        for (;;) {
        }
    }
    run_pl_selftest();

    for (;;) {
        char received_character = 0;
        if (uart1_getc_try(&received_character) == CELER_TRUE) {
            if (received_character == 'r') {
                run_pl_selftest();
            } else {
                (void) uart1_putc(received_character);
            }
        }
    }
}
