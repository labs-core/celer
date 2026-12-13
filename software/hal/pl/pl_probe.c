/**
 * @file      pl_probe.c
 * @brief     MMIO driver implementation for the PL AXI4-Lite platform probe.
 * @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
 * @author    Manoel Serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#include "hal/pl/pl_probe.h"
#include "directives.h"
#include "macro.h"

/* Register offsets matching hardware/rtl/celer_axi_pkg.vhd */
#define REGISTER_ID         0x00UL
#define REGISTER_VERSION    0x04UL
#define REGISTER_SCRATCH    0x08UL
#define REGISTER_CYCLE_LOW  0x0CUL
#define REGISTER_CYCLE_HIGH 0x10UL
#define REGISTER_OPERAND_A  0x14UL
#define REGISTER_OPERAND_B  0x18UL
#define REGISTER_RESULT_XOR 0x1CUL

uint32_t pl_probe_id(void)
{
    return CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_ID);
}

uint32_t pl_probe_version(void)
{
    return CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_VERSION);
}

void pl_probe_set_scratch(uint32_t value)
{
    CELER_mmio_write32(CELER_PL_PROBE_BASE + REGISTER_SCRATCH, value);
}

uint32_t pl_probe_get_scratch(void)
{
    return CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_SCRATCH);
}

uint64_t pl_probe_cycles(void)
{
    uint32_t saved_cpsr;
    uint32_t cycle_low;
    uint32_t cycle_high;

    /* Mask IRQs across CYCLE_LO -> CYCLE_HI so an ISR cannot overwrite cycle_high_shadow */
    CELER_IRQ_SAVE(saved_cpsr);
    cycle_low  = CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_CYCLE_LOW);
    cycle_high = CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_CYCLE_HIGH);
    CELER_IRQ_RESTORE(saved_cpsr);

    return ((uint64_t) cycle_high << 32U) | (uint64_t) cycle_low;
}

uint32_t pl_probe_xor(uint32_t operand_a, uint32_t operand_b)
{
    CELER_mmio_write32(CELER_PL_PROBE_BASE + REGISTER_OPERAND_A, operand_a);
    CELER_mmio_write32(CELER_PL_PROBE_BASE + REGISTER_OPERAND_B, operand_b);
    return CELER_mmio_read32(CELER_PL_PROBE_BASE + REGISTER_RESULT_XOR);
}
