/**
 * @file      directives.h
 * @brief     Zynq-7020 physical memory map and compile-time platform constants.
 * @see       AMD UG585 Table 4-1, Chapter 7, Chapter 25, Appendices B.28 & B.33
 * @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
 * @author    Manoel Serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#ifndef CELER_DIRECTIVES_H_
#define CELER_DIRECTIVES_H_

/* Zynq-7000 PS peripheral base addresses (AMD UG585 Table 4-1) */
#define CELER_PS_UART1_BASE      0xE0001000UL
#define CELER_PS_SLCR_BASE       0xF8000000UL
#define CELER_PS_GIC_CPU_BASE    0xF8F00100UL
#define CELER_PS_GIC_DIST_BASE   0xF8F01000UL

/* PL M_AXI_GP0 probe base (must match hardware/scripts/build_bitstream.tcl) */
#define CELER_PL_PROBE_BASE      0x43C00000UL
#define CELER_PL_FCLK0_HZ        100000000UL

/* Bounded hardware polling ceiling (RTCA DO-178C) */
#define CELER_UART_TIMEOUT_LOOPS 1000000UL

#endif /* CELER_DIRECTIVES_H_ */
