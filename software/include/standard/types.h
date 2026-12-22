/**
 * @file      types.h
 * @brief     Freestanding fixed-width types, MMIO qualifiers, and status codes.
 * @see       ISO/IEC 9899:2011, ARM IHI 0042F Section 4.1
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#ifndef CELER_STD_TYPES_H_
#define CELER_STD_TYPES_H_

#ifndef NULL
    #define NULL ((void *) 0)
#endif

#define CELER_RO volatile const
#define CELER_WO volatile
#define CELER_RW volatile

typedef signed char        int8_t;
typedef unsigned char      uint8_t;
typedef signed short       int16_t;
typedef unsigned short     uint16_t;
typedef signed int         int32_t;
typedef unsigned int       uint32_t;
typedef signed long long   int64_t;
typedef unsigned long long uint64_t;
typedef uint32_t           uintptr_t;
typedef uint32_t           size_t;
typedef uint8_t            bool_t;

#define CELER_FALSE ((bool_t) 0U)
#define CELER_TRUE  ((bool_t) 1U)

typedef enum {
    CELER_OK          = 0U,
    CELER_ERR_TIMEOUT = 1U,
    CELER_ERR_NULL    = 2U,
    CELER_ERR_FAULT   = 3U,
    CELER_ERR_AUTH    = 4U,
    CELER_ERR_INVALID = 5U
} celer_status_t;

_Static_assert(sizeof(uint8_t)  == 1U, "uint8_t != 1B");
_Static_assert(sizeof(uint16_t) == 2U, "uint16_t != 2B");
_Static_assert(sizeof(uint32_t) == 4U, "uint32_t != 4B");
_Static_assert(sizeof(uint64_t) == 8U, "uint64_t != 8B");

#endif /* CELER_STD_TYPES_H_ */
