/**
 * @file      uart1.c
 * @brief     Zynq-7000 PS UART1 bounded-polling driver implementation.
 * @see       AMD UG585 Chapter 19 & Appendix B.33
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#include "celer/uart/uart1.h"
#include "define.h"
#include "macro.h"

/* Cadence UART1 register offsets and bitfields (AMD UG585 Appendix B.33) */
#define UART_CONTROL_OFFSET    0x00UL
#define UART_STATUS_OFFSET     0x2CUL
#define UART_FIFO_OFFSET       0x30UL

#define UART_CONTROL_RX_RESET  CELER_BIT(0U)
#define UART_CONTROL_TX_RESET  CELER_BIT(1U)
#define UART_CONTROL_RX_ENABLE CELER_BIT(2U)
#define UART_CONTROL_TX_ENABLE CELER_BIT(4U)

#define UART_STATUS_RX_EMPTY   CELER_BIT(1U)
#define UART_STATUS_TX_FULL    CELER_BIT(4U)

celer_status_t CELER_UART1_init(void)
{
    uint32_t timeout = CELER_UART_TIMEOUT_LOOPS;

    CELER_mmio_write32(CELER_PS_UART1_BASE + UART_CONTROL_OFFSET,
                       UART_CONTROL_TX_RESET | UART_CONTROL_RX_RESET);
    CELER_mmio_sync();

    while ((CELER_mmio_read32(CELER_PS_UART1_BASE + UART_CONTROL_OFFSET) &
            (UART_CONTROL_TX_RESET | UART_CONTROL_RX_RESET)) != 0U) {
        if (timeout == 0U) {
            return CELER_ERR_TIMEOUT;
        }
        timeout--;
    }

    CELER_mmio_write32(CELER_PS_UART1_BASE + UART_CONTROL_OFFSET,
                       UART_CONTROL_TX_ENABLE | UART_CONTROL_RX_ENABLE);
    CELER_mmio_sync();
    return CELER_OK;
}

celer_status_t CELER_UART1_putc(char character)
{
    uint32_t timeout = CELER_UART_TIMEOUT_LOOPS;

    while ((CELER_mmio_read32(CELER_PS_UART1_BASE + UART_STATUS_OFFSET) & UART_STATUS_TX_FULL) != 0U) {
        if (timeout == 0U) {
            return CELER_ERR_TIMEOUT;
        }
        timeout--;
    }

    CELER_mmio_write32(CELER_PS_UART1_BASE + UART_FIFO_OFFSET, (uint32_t) (uint8_t) character);
    return CELER_OK;
}

celer_status_t CELER_UART1_puts(const char *text)
{
    celer_status_t status = CELER_OK;

    if (text == NULL) {
        return CELER_ERR_NULL;
    }

    while ((*text != '\0') && (status == CELER_OK)) {
        if (*text == '\n') {
            status = CELER_UART1_putc('\r');
        }
        if (status == CELER_OK) {
            status = CELER_UART1_putc(*text);
        }
        text++;
    }

    return status;
}

void CELER_UART1_put_hex32(uint32_t value)
{
    static const char hex_digits[] = "0123456789ABCDEF";
    (void) CELER_UART1_puts("0x");
    for (int32_t bit_shift = 28; bit_shift >= 0; bit_shift -= 4) {
        (void) CELER_UART1_putc(hex_digits[(value >> (uint32_t) bit_shift) & 0xFU]);
    }
}

void CELER_UART1_put_hex64(uint64_t value)
{
    static const char hex_digits[] = "0123456789ABCDEF";
    (void) CELER_UART1_puts("0x");
    for (int32_t bit_shift = 60; bit_shift >= 0; bit_shift -= 4) {
        (void) CELER_UART1_putc(hex_digits[(value >> (uint32_t) bit_shift) & 0xFU]);
    }
}

bool_t CELER_UART1_getc_try(char *output_character)
{
    if (output_character == NULL) {
        return CELER_FALSE;
    }
    if ((CELER_mmio_read32(CELER_PS_UART1_BASE + UART_STATUS_OFFSET) & UART_STATUS_RX_EMPTY) != 0U) {
        return CELER_FALSE;
    }
    *output_character = (char) (CELER_mmio_read32(CELER_PS_UART1_BASE + UART_FIFO_OFFSET) & 0xFFU);
    return CELER_TRUE;
}
