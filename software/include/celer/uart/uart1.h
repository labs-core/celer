/**
 * @file      uart1.h
 * @brief     Zynq-7000 PS UART1 bounded-polling driver API (MIO 8..9).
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
#ifndef CELER_UART1_H_
#define CELER_UART1_H_

#include "standard/types.h"

/**
 * @brief  Reset TX/RX FIFOs and enable UART1 transmit/receive paths.
 * @pre    ps7_init must have configured MIO 8..9, UART1 clock, 8N1 mode, and baud rate.
 * @see    AMD UG585 Section 19.3.1
 * @return CELER_OK on success, CELER_ERR_TIMEOUT if FIFO reset fails to clear.
 */
celer_status_t CELER_UART1_init(void);

celer_status_t CELER_UART1_putc(char character);
celer_status_t CELER_UART1_puts(const char *text);
void           CELER_UART1_put_hex32(uint32_t value);
void           CELER_UART1_put_hex64(uint64_t value);

/**
 * @brief      Non-blocking read of one byte from the UART1 RX FIFO.
 * @see        AMD UG585 Section 19.3.3
 * @param[out] output_character  Destination byte pointer.
 * @return     CELER_TRUE if a byte was read, CELER_FALSE if @p output_character is NULL or FIFO is empty.
 */
bool_t CELER_UART1_getc_try(char *output_character);

#endif /* CELER_UART1_H_ */
