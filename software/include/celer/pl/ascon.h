/**
 * @file      ascon.h
 * @brief     MMIO driver API for the PL AXI4-Lite NIST SP 800-232 Ascon engine (0x43C1_0000).
 * @see       NIST SP 800-232, ARM IHI 0022E Section B1.1, AMD UG585 Table 4-1
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#ifndef CELER_PL_ASCON_H_
#define CELER_PL_ASCON_H_

#include "standard/types.h"

#define CELER_PL_ASCON_MAGIC          0x4153434EUL /* "ASCN" */
#define CELER_PL_ASCON_VERSION        0x00010000UL /* v1.0.0 */

#define CELER_PL_ASCON_KEY_BYTES      16U
#define CELER_PL_ASCON_NONCE_BYTES    16U
#define CELER_PL_ASCON_TAG_BYTES      16U
#define CELER_PL_ASCON_HASH_BYTES     32U
#define CELER_PL_ASCON_CXOF_MAX_BYTES 256U

uint32_t CELER_PL_ASCON_id(void);
uint32_t CELER_PL_ASCON_version(void);
uint32_t CELER_PL_ASCON_status(void);
uint32_t CELER_PL_ASCON_rounds_per_cycle(void);

/**
 * @brief Synchronously zeroize internal Ascon engine state and staging registers.
 * @see   ISO/IEC 19790:2012 Section 7.9.7
 */
void CELER_PL_ASCON_zeroize(void);

/**
 * @brief      Execute Ascon-AEAD128 authenticated encryption on the PL engine.
 * @see        NIST SP 800-232 Section 4.1.1
 */
celer_status_t CELER_PL_ASCON_AEAD128_encrypt(
    const uint8_t *key,
    const uint8_t *nonce,
    const uint8_t *associated_data,
    size_t         associated_data_length,
    const uint8_t *plaintext,
    size_t         plaintext_length,
    uint8_t       *ciphertext,
    uint8_t       *tag
);

/**
 * @brief      Execute Ascon-AEAD128 authenticated decryption on the PL engine.
 * @see        NIST SP 800-232 Section 4.1.2
 * @warning    If tag verification fails, plaintext is zeroized before returning CELER_ERR_AUTH.
 */
celer_status_t CELER_PL_ASCON_AEAD128_decrypt(
    const uint8_t *key,
    const uint8_t *nonce,
    const uint8_t *associated_data,
    size_t         associated_data_length,
    const uint8_t *ciphertext,
    size_t         ciphertext_length,
    const uint8_t *expected_tag,
    uint8_t       *plaintext
);

/**
 * @brief      Compute a 32-byte Ascon-Hash256 digest on the PL engine.
 * @see        NIST SP 800-232 Section 5.1
 */
celer_status_t CELER_PL_ASCON_HASH256_digest(
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *digest
);

/**
 * @brief      Compute arbitrary-length Ascon-XOF128 output on the PL engine.
 * @see        NIST SP 800-232 Section 5.2
 */
celer_status_t CELER_PL_ASCON_XOF128_squeeze(
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *output,
    size_t         output_length
);

/**
 * @brief      Compute arbitrary-length Ascon-CXOF128 output on the PL engine.
 * @see        NIST SP 800-232 Section 5.3
 */
celer_status_t CELER_PL_ASCON_CXOF128_squeeze(
    const uint8_t *customization,
    size_t         customization_length,
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *output,
    size_t         output_length
);

#endif /* CELER_PL_ASCON_H_ */
