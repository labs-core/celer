/**
 * @file      pl_probe.h
 * @brief     MMIO driver API for the PL AXI4-Lite platform probe (0x43C0_0000).
 * @see       ARM IHI 0022E Section B1.1, AMD UG585 Table 4-1
 * @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
 * @author    Manoel Serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#ifndef CELER_PL_PROBE_H_
#define CELER_PL_PROBE_H_

#include "types.h"

#define CELER_PL_PROBE_MAGIC   0x43454C52UL /* "CELR" */
#define CELER_PL_PROBE_VERSION 0x00010000UL /* v1.0.0 */

uint32_t pl_probe_id(void);
uint32_t pl_probe_version(void);
void     pl_probe_set_scratch(uint32_t value);
uint32_t pl_probe_get_scratch(void);

/**
 * @brief   Read atomic 64-bit PL fabric cycle counter (FCLK_CLK0 ticks).
 * @warning Not SMP-reentrant: hardware exposes a single shared cycle_high_shadow latch.
 *          IRQ safety on CPU0 is enforced internally via CELER_IRQ_SAVE/RESTORE.
 * @return  64-bit cycle count since PL reset deassertion.
 */
uint64_t pl_probe_cycles(void);

uint32_t pl_probe_xor(uint32_t operand_a, uint32_t operand_b);

#endif /* CELER_PL_PROBE_H_ */
