/**
 * @file      startup.S
 * @brief     ARMv7-A Cortex-A9 exception vector table and bare-metal reset entry.
 * @see       ARM DDI 0406C Sections B1.8.1, B4.1.106, B4.1.130, B4.1.156; AMD UG585 Ch. 3
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
.syntax unified
.arm

.extern CELER_application_hook

/* 32-byte alignment required by CP15 VBAR (ARM DDI 0406C B4.1.156) */
.section .vectors, "ax"
.align 5
.global _vectors
_vectors:
    ldr pc, =_reset_handler
    ldr pc, =_undef_handler
    ldr pc, =_svc_handler
    ldr pc, =_pabt_handler
    ldr pc, =_dabt_handler
    b   .
    ldr pc, =_irq_handler
    ldr pc, =_fiq_handler

.section .text.boot, "ax"
.global _reset_handler
.type _reset_handler, %function
_reset_handler:
    /* Mask IRQ/FIQ in SVC mode and park secondary core CPU1 (MPIDR.Aff0 != 0) */
    cpsid if, #0x13
    mrc p15, 0, r0, c0, c0, 5
    and r0, r0, #0x3
    cmp r0, #0
    bne _cpu_park

    /* Install VBAR and clear SCTLR.V (disable high vectors) */
    ldr r0, =_vectors
    mcr p15, 0, r0, c12, c0, 0
    isb
    mrc p15, 0, r0, c1, c0, 0
    bic r0, r0, #(1 << 13)
    mcr p15, 0, r0, c1, c0, 0
    isb

    /* Per-mode stack setup (UND, ABT, IRQ, SVC) */
    cps #0x1B
    ldr sp, =__und_stack_top__
    cps #0x17
    ldr sp, =__abt_stack_top__
    cps #0x12
    ldr sp, =__irq_stack_top__
    cps #0x13
    ldr sp, =__svc_stack_top__

    /* Zero .bss (ISO/IEC 9899:2011 Section 6.7.9) */
    ldr r0, =__bss_start__
    ldr r1, =__bss_end__
    mov r2, #0
1:
    cmp r0, r1
    bhs 2f
    str r2, [r0], #4
    b   1b
2:

    bl  CELER_application_hook

_cpu_park:
    wfe
    b   _cpu_park

.size _reset_handler, .-_reset_handler

.weak _undef_handler
.weak _svc_handler
.weak _pabt_handler
.weak _dabt_handler
.weak _irq_handler
.weak _fiq_handler
_undef_handler:
_svc_handler:
_pabt_handler:
_dabt_handler:
_irq_handler:
_fiq_handler:
    b   .
