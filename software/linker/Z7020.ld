/**
 * @file      Z7020.ld
 * @brief     Zynq-7020 (PlutoSky-R1, 1 GB DDR3) bare-metal linker script.
 * @see       AMD UG585 Table 4-1, ARM DDI 0406C B4.1.156, ARM IHI 0042F 5.2.1.2
 * @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
 * @author    Manoel Serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
ENTRY(_reset_handler)

/* Lower 1 MB reserved for OCM/MMU tables */
MEMORY
{
    DDR (rwx) : ORIGIN = 0x00100000, LENGTH = 0x3FF00000
}

SECTIONS
{
    /* 32-byte alignment required for CP15 VBAR */
    .text : ALIGN(32)
    {
        KEEP(*(.vectors))
        KEEP(*(.text.boot))
        *(.text*)
        *(.rodata*)
    } > DDR

    .data : ALIGN(8)
    {
        __data_start__ = .;
        *(.data*)
        __data_end__ = .;
    } > DDR

    .bss (NOLOAD) : ALIGN(8)
    {
        __bss_start__ = .;
        *(.bss*)
        *(COMMON)
        . = ALIGN(8);
        __bss_end__ = .;
    } > DDR

    /* 16-byte aligned stacks (exceeds AAPCS 8-byte SP requirement) */
    .stack (NOLOAD) : ALIGN(16)
    {
        __stack_bottom__ = .;
        . += 0x1000;
        __und_stack_top__ = .;
        . += 0x1000;
        __abt_stack_top__ = .;
        . += 0x4000;
        __irq_stack_top__ = .;
        . += 0x10000;
        __svc_stack_top__ = .;
    } > DDR

    /DISCARD/ :
    {
        *(.ARM.exidx*)
        *(.ARM.extab*)
        *(.comment)
        *(.note*)
    }
}
