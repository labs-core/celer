/**
 * @file      macro.h
 * @brief     Compiler attributes, ARMv7-A barriers, CPSR IRQ masking, and MMIO accessors.
 * @see       ARM DDI 0406C Sections A8.8.42, A8.8.43, A8.8.53, B9.3
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#ifndef CELER_MACRO_H_
#define CELER_MACRO_H_

#include "standard/types.h"

#define CELER_ATTR_INLINE     static inline __attribute__((always_inline))
#define CELER_ATTR_NOINLINE   __attribute__((noinline))
#define CELER_ATTR_ALIGNED(n) __attribute__((aligned(n)))
#define CELER_ATTR_VOLATILE   volatile
#define CELER_ATTR_NORETURN   _Noreturn

#define CELER_BIT(bit_index)                (1U << (bit_index))
#define CELER_ALIGN_UP(value, alignment)    (((value) + ((alignment) - 1U)) & ~((alignment) - 1U))
#define CELER_IS_ALIGNED(value, alignment)  (((value) & ((alignment) - 1U)) == 0U)
#define CELER_ARRAY_SIZE(array)             (sizeof(array) / sizeof((array)[0]))

CELER_ATTR_INLINE uint32_t CELER_min_u32(uint32_t first, uint32_t second)
{
    return (first < second) ? first : second;
}

/* ARMv7-A synchronization barriers (ARM DDI 0406C Sections A8.8.42, A8.8.43, A8.8.53) */
#define CELER_DSB() __asm__ volatile ("dsb sy" ::: "memory")
#define CELER_DMB() __asm__ volatile ("dmb sy" ::: "memory")
#define CELER_ISB() __asm__ volatile ("isb sy" ::: "memory")

/**
 * @brief      Save CPSR and mask IRQs.
 * @see        ARM DDI 0406C Sections B9.3.2 and B9.3.9
 * @param[out] saved_cpsr  Receives previous CPSR.
 */
#define CELER_IRQ_SAVE(saved_cpsr) do { \
    __asm__ volatile ("mrs %0, cpsr\n\tcpsid i" : "=r" (saved_cpsr) :: "memory"); \
} while (0)

/**
 * @brief      Restore saved CPSR control/mask bits.
 * @pre        Must execute in the same ARM mode as CELER_IRQ_SAVE (cpsr_c includes M[4:0]).
 * @see        ARM DDI 0406C Section B9.3.11
 * @param[in]  saved_cpsr  Saved CPSR from CELER_IRQ_SAVE.
 */
#define CELER_IRQ_RESTORE(saved_cpsr) do { \
    __asm__ volatile ("msr cpsr_c, %0" : : "r" (saved_cpsr) : "memory"); \
} while (0)

/**
 * @brief      Ordered 32-bit MMIO read (post-read DMB SY).
 * @pre        @p address must be 4-byte aligned.
 * @param[in]  address  Physical register address.
 * @return     32-bit register value.
 */
CELER_ATTR_INLINE uint32_t CELER_mmio_read32(uintptr_t address)
{
    uint32_t value = *((CELER_RO uint32_t *) address);
    CELER_DMB();
    return value;
}

/**
 * @brief      Ordered 32-bit MMIO write (pre-write DMB SY).
 * @pre        @p address must be 4-byte aligned.
 * @param[in]  address  Physical register address.
 * @param[in]  value    32-bit value to write.
 */
CELER_ATTR_INLINE void CELER_mmio_write32(uintptr_t address, uint32_t value)
{
    CELER_DMB();
    *((CELER_WO uint32_t *) address) = value;
}

/**
 * @brief Ensure prior buffered MMIO writes reach the subordinate (DSB SY).
 */
CELER_ATTR_INLINE void CELER_mmio_sync(void)
{
    CELER_DSB();
}

#endif /* CELER_MACRO_H_ */
