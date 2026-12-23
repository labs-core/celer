/**
 * @file      ascon.c
 * @brief     MMIO driver implementation for the PL AXI4-Lite NIST SP 800-232 Ascon engine.
 * @see       NIST SP 800-232, ISO/IEC 19790:2012 Section 7.9.7, RTCA DO-178C
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#include "celer/pl/ascon.h"
#include "define.h"
#include "macro.h"

/* Register offsets matching hardware/source/axi/package.vhd */
#define REGISTER_ID             0x00UL
#define REGISTER_VERSION        0x04UL
#define REGISTER_STATUS         0x08UL
#define REGISTER_CONTROL        0x0CUL
#define REGISTER_KEY_0          0x10UL
#define REGISTER_NONCE_0        0x20UL
#define REGISTER_EXPECTED_TAG_0 0x30UL
#define REGISTER_DATA_IN_0      0x40UL
#define REGISTER_DATA_IN_CTRL   0x50UL
#define REGISTER_DATA_OUT_CTRL  0x54UL
#define REGISTER_DATA_OUT_0     0x60UL
#define REGISTER_TAG_0          0x70UL

/* ASCON_STATUS bit masks */
#define STATUS_BUSY_BIT         (1UL << 0U)
#define STATUS_DONE_BIT         (1UL << 1U)
#define STATUS_INPUT_READY_BIT  (1UL << 2U)
#define STATUS_OUTPUT_VALID_BIT (1UL << 3U)
#define STATUS_TAG_VALID_BIT    (1UL << 4U)
#define STATUS_TAG_VERIFIED_BIT (1UL << 5U)
#define STATUS_ERROR_CFG_BIT    (1UL << 6U)
#define STATUS_ROUNDS_SHIFT     16U
#define STATUS_ROUNDS_MASK      0x1FUL

/* ASCON_CONTROL bit fields */
#define CONTROL_START_BIT       (1UL << 0U)
#define CONTROL_ZEROIZE_BIT     (1UL << 1U)
#define CONTROL_MODE_SHIFT      2U
#define CONTROL_HAS_AD_BIT      (1UL << 5U)
#define CONTROL_CUSTOM_SHIFT    8U

/* Ascon mode encodings matching hardware/source/ascon/package.vhd */
#define MODE_AEAD128_ENCRYPT    0UL
#define MODE_AEAD128_DECRYPT    1UL
#define MODE_HASH256            2UL
#define MODE_XOF128             3UL
#define MODE_CXOF128            4UL

/* ASCON_DATA_IN_CTRL / ASCON_DATA_OUT_CTRL bit fields */
#define IN_CTRL_LAST_BIT        (1UL << 5U)
#define IN_CTRL_PUSH_BIT        (1UL << 8U)
#define OUT_CTRL_POP_BIT        (1UL << 0U)
#define OUT_CTRL_CONTINUE_BIT   (1UL << 1U)

static uint32_t pack_little_endian_32(const uint8_t *buffer, size_t offset, size_t limit)
{
    uint32_t word = 0U;
    size_t   index;

    for (index = 0U; index < 4U; index++) {
        if ((offset + index) < limit) {
            word |= ((uint32_t) buffer[offset + index]) << (8U * (uint32_t) index);
        }
    }
    return word;
}

static void unpack_little_endian_32(uint32_t word, uint8_t *buffer, size_t offset, size_t limit)
{
    size_t index;

    for (index = 0U; index < 4U; index++) {
        if ((offset + index) < limit) {
            buffer[offset + index] = (uint8_t) ((word >> (8U * (uint32_t) index)) & 0xFFUL);
        }
    }
}

static void scrub_buffer(uint8_t *buffer, size_t length)
{
    CELER_ATTR_VOLATILE uint8_t *volatile_pointer = buffer;
    size_t            index;

    for (index = 0U; index < length; index++) {
        volatile_pointer[index] = 0U;
    }
}

static void write_bank_128(uintptr_t register_offset, const uint8_t *bytes_16)
{
    size_t word_index;

    for (word_index = 0U; word_index < 4U; word_index++) {
        uint32_t word = pack_little_endian_32(bytes_16, word_index * 4U, 16U);
        CELER_mmio_write32(CELER_PL_ASCON_BASE + register_offset + (word_index * 4U), word);
    }
}

static celer_status_t wait_status_mask(uint32_t required_mask, uint32_t *status_out)
{
    uint32_t attempts;

    for (attempts = 0U; attempts < CELER_ASCON_TIMEOUT_LOOPS; attempts++) {
        uint32_t status_value = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_STATUS);
        if ((status_value & STATUS_ERROR_CFG_BIT) != 0U) {
            if (status_out != NULL) {
                *status_out = status_value;
            }
            return CELER_ERR_FAULT;
        }
        if ((status_value & required_mask) != 0U) {
            if (status_out != NULL) {
                *status_out = status_value;
            }
            return CELER_OK;
        }
    }
    return CELER_ERR_TIMEOUT;
}

static celer_status_t push_absorb_stream(const uint8_t *stream, size_t stream_length, size_t rate_bytes)
{
    size_t offset    = 0U;
    size_t remaining = stream_length;

    if (remaining == 0U) {
        celer_status_t status = wait_status_mask(STATUS_INPUT_READY_BIT, NULL);
        if (status != CELER_OK) {
            return status;
        }
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0, 0U);
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 4U, 0U);
        if (rate_bytes == 16U) {
            CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 8U, 0U);
            CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 12U, 0U);
        }
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_CTRL, IN_CTRL_PUSH_BIT | IN_CTRL_LAST_BIT);
        return CELER_OK;
    }

    while (remaining > 0U) {
        size_t         chunk  = (remaining > rate_bytes) ? rate_bytes : remaining;
        uint32_t       ctrl   = IN_CTRL_PUSH_BIT | (uint32_t) chunk;
        celer_status_t status = wait_status_mask(STATUS_INPUT_READY_BIT, NULL);
        if (status != CELER_OK) {
            return status;
        }

        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0,
            pack_little_endian_32(stream, offset + 0U, offset + chunk)
        );
        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 4U,
            pack_little_endian_32(stream, offset + 4U, offset + chunk)
        );
        if (rate_bytes == 16U) {
            CELER_mmio_write32(
                CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 8U,
                pack_little_endian_32(stream, offset + 8U, offset + chunk)
            );
            CELER_mmio_write32(
                CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 12U,
                pack_little_endian_32(stream, offset + 12U, offset + chunk)
            );
        }

        if (remaining <= rate_bytes) {
            ctrl |= IN_CTRL_LAST_BIT;
        }
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_CTRL, ctrl);

        offset    += chunk;
        remaining -= chunk;
    }

    return CELER_OK;
}

static celer_status_t run_aead_payload_stream(
    const uint8_t *input_buffer,
    size_t         payload_length,
    uint8_t       *output_buffer
)
{
    size_t offset    = 0U;
    size_t remaining = payload_length;

    if (remaining == 0U) {
        return push_absorb_stream(NULL, 0U, 16U);
    }

    while (remaining > 0U) {
        size_t         chunk  = (remaining > 16U) ? 16U : remaining;
        uint32_t       ctrl   = IN_CTRL_PUSH_BIT | (uint32_t) chunk;
        celer_status_t status = wait_status_mask(STATUS_INPUT_READY_BIT, NULL);
        uint32_t       word_0;
        uint32_t       word_1;
        uint32_t       word_2;
        uint32_t       word_3;

        if (status != CELER_OK) {
            return status;
        }

        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0,
            pack_little_endian_32(input_buffer, offset + 0U, offset + chunk)
        );
        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 4U,
            pack_little_endian_32(input_buffer, offset + 4U, offset + chunk)
        );
        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 8U,
            pack_little_endian_32(input_buffer, offset + 8U, offset + chunk)
        );
        CELER_mmio_write32(
            CELER_PL_ASCON_BASE + REGISTER_DATA_IN_0 + 12U,
            pack_little_endian_32(input_buffer, offset + 12U, offset + chunk)
        );

        if (remaining <= 16U) {
            ctrl |= IN_CTRL_LAST_BIT;
        }
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_IN_CTRL, ctrl);

        status = wait_status_mask(STATUS_OUTPUT_VALID_BIT, NULL);
        if (status != CELER_OK) {
            return status;
        }

        word_0 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0);
        word_1 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0 + 4U);
        word_2 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0 + 8U);
        word_3 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0 + 12U);
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_CTRL, OUT_CTRL_POP_BIT);

        unpack_little_endian_32(word_0, output_buffer, offset + 0U, offset + chunk);
        unpack_little_endian_32(word_1, output_buffer, offset + 4U, offset + chunk);
        unpack_little_endian_32(word_2, output_buffer, offset + 8U, offset + chunk);
        unpack_little_endian_32(word_3, output_buffer, offset + 12U, offset + chunk);

        offset    += chunk;
        remaining -= chunk;
    }

    return CELER_OK;
}

static celer_status_t run_sponge_squeeze(uint8_t *output, size_t output_length, bool_t is_fixed_hash)
{
    size_t produced = 0U;

    while (produced < output_length) {
        size_t         remaining = output_length - produced;
        size_t         take      = (remaining > 8U) ? 8U : remaining;
        uint32_t       out_ctrl  = OUT_CTRL_POP_BIT;
        celer_status_t status    = wait_status_mask(STATUS_OUTPUT_VALID_BIT, NULL);
        uint32_t       word_0;
        uint32_t       word_1;

        if (status != CELER_OK) {
            return status;
        }

        word_0 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0);
        word_1 = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_0 + 4U);

        if ((is_fixed_hash == CELER_FALSE) && (remaining > 8U)) {
            out_ctrl |= OUT_CTRL_CONTINUE_BIT;
        }
        CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_DATA_OUT_CTRL, out_ctrl);

        unpack_little_endian_32(word_0, output, produced + 0U, produced + take);
        unpack_little_endian_32(word_1, output, produced + 4U, produced + take);
        produced += take;
    }

    return wait_status_mask(STATUS_DONE_BIT, NULL);
}

uint32_t CELER_PL_ASCON_id(void)
{
    return CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_ID);
}

uint32_t CELER_PL_ASCON_version(void)
{
    return CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_VERSION);
}

uint32_t CELER_PL_ASCON_status(void)
{
    return CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_STATUS);
}

uint32_t CELER_PL_ASCON_rounds_per_cycle(void)
{
    uint32_t status_value = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_STATUS);
    return (status_value >> STATUS_ROUNDS_SHIFT) & STATUS_ROUNDS_MASK;
}

void CELER_PL_ASCON_zeroize(void)
{
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, CONTROL_ZEROIZE_BIT);
}

celer_status_t CELER_PL_ASCON_AEAD128_encrypt(
    const uint8_t *key,
    const uint8_t *nonce,
    const uint8_t *associated_data,
    size_t         associated_data_length,
    const uint8_t *plaintext,
    size_t         plaintext_length,
    uint8_t       *ciphertext,
    uint8_t       *tag
)
{
    uint32_t       control_word;
    uint32_t       status_word = 0U;
    celer_status_t status;
    size_t         word_index;

    if ((key == NULL) || (nonce == NULL) || (tag == NULL)) {
        return CELER_ERR_NULL;
    }
    if ((associated_data_length > 0U) && (associated_data == NULL)) {
        return CELER_ERR_NULL;
    }
    if ((plaintext_length > 0U) && ((plaintext == NULL) || (ciphertext == NULL))) {
        return CELER_ERR_NULL;
    }

    write_bank_128(REGISTER_KEY_0, key);
    write_bank_128(REGISTER_NONCE_0, nonce);

    control_word = CONTROL_START_BIT | (MODE_AEAD128_ENCRYPT << CONTROL_MODE_SHIFT);
    if (associated_data_length > 0U) {
        control_word |= CONTROL_HAS_AD_BIT;
    }
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, control_word);

    if (associated_data_length > 0U) {
        status = push_absorb_stream(associated_data, associated_data_length, 16U);
        if (status != CELER_OK) {
            CELER_PL_ASCON_zeroize();
            return status;
        }
    }

    status = run_aead_payload_stream(plaintext, plaintext_length, ciphertext);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
        return status;
    }

    status = wait_status_mask(STATUS_DONE_BIT, &status_word);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
        return status;
    }
    if ((status_word & STATUS_TAG_VALID_BIT) == 0U) {
        CELER_PL_ASCON_zeroize();
        return CELER_ERR_FAULT;
    }

    for (word_index = 0U; word_index < 4U; word_index++) {
        uint32_t tag_word = CELER_mmio_read32(CELER_PL_ASCON_BASE + REGISTER_TAG_0 + (word_index * 4U));
        unpack_little_endian_32(tag_word, tag, word_index * 4U, 16U);
    }

    return CELER_OK;
}

celer_status_t CELER_PL_ASCON_AEAD128_decrypt(
    const uint8_t *key,
    const uint8_t *nonce,
    const uint8_t *associated_data,
    size_t         associated_data_length,
    const uint8_t *ciphertext,
    size_t         ciphertext_length,
    const uint8_t *expected_tag,
    uint8_t       *plaintext
)
{
    uint32_t       control_word;
    uint32_t       status_word = 0U;
    celer_status_t status;

    if ((key == NULL) || (nonce == NULL) || (expected_tag == NULL)) {
        return CELER_ERR_NULL;
    }
    if ((associated_data_length > 0U) && (associated_data == NULL)) {
        return CELER_ERR_NULL;
    }
    if ((ciphertext_length > 0U) && ((ciphertext == NULL) || (plaintext == NULL))) {
        return CELER_ERR_NULL;
    }

    write_bank_128(REGISTER_KEY_0, key);
    write_bank_128(REGISTER_NONCE_0, nonce);
    write_bank_128(REGISTER_EXPECTED_TAG_0, expected_tag);

    control_word = CONTROL_START_BIT | (MODE_AEAD128_DECRYPT << CONTROL_MODE_SHIFT);
    if (associated_data_length > 0U) {
        control_word |= CONTROL_HAS_AD_BIT;
    }
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, control_word);

    if (associated_data_length > 0U) {
        status = push_absorb_stream(associated_data, associated_data_length, 16U);
        if (status != CELER_OK) {
            CELER_PL_ASCON_zeroize();
            return status;
        }
    }

    status = run_aead_payload_stream(ciphertext, ciphertext_length, plaintext);
    if (status != CELER_OK) {
        if (ciphertext_length > 0U) {
            scrub_buffer(plaintext, ciphertext_length);
        }
        CELER_PL_ASCON_zeroize();
        return status;
    }

    status = wait_status_mask(STATUS_DONE_BIT, &status_word);
    if (status != CELER_OK) {
        if (ciphertext_length > 0U) {
            scrub_buffer(plaintext, ciphertext_length);
        }
        CELER_PL_ASCON_zeroize();
        return status;
    }

    /* NIST SP 800-232 Section 4.1.2: release plaintext only when tag verifies */
    if ((status_word & STATUS_TAG_VERIFIED_BIT) == 0U) {
        if (ciphertext_length > 0U) {
            scrub_buffer(plaintext, ciphertext_length);
        }
        return CELER_ERR_AUTH;
    }

    return CELER_OK;
}

celer_status_t CELER_PL_ASCON_HASH256_digest(
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *digest
)
{
    uint32_t       control_word;
    celer_status_t status;

    if (digest == NULL) {
        return CELER_ERR_NULL;
    }
    if ((message_length > 0U) && (message == NULL)) {
        return CELER_ERR_NULL;
    }

    control_word = CONTROL_START_BIT | (MODE_HASH256 << CONTROL_MODE_SHIFT);
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, control_word);

    status = push_absorb_stream(message, message_length, 8U);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
        return status;
    }

    status = run_sponge_squeeze(digest, CELER_PL_ASCON_HASH_BYTES, CELER_TRUE);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
    }
    return status;
}

celer_status_t CELER_PL_ASCON_XOF128_squeeze(
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *output,
    size_t         output_length
)
{
    uint32_t       control_word;
    celer_status_t status;

    if (output_length == 0U) {
        return CELER_ERR_INVALID;
    }
    if (output == NULL) {
        return CELER_ERR_NULL;
    }
    if ((message_length > 0U) && (message == NULL)) {
        return CELER_ERR_NULL;
    }

    control_word = CONTROL_START_BIT | (MODE_XOF128 << CONTROL_MODE_SHIFT);
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, control_word);

    status = push_absorb_stream(message, message_length, 8U);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
        return status;
    }

    status = run_sponge_squeeze(output, output_length, CELER_FALSE);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
    }
    return status;
}

celer_status_t CELER_PL_ASCON_CXOF128_squeeze(
    const uint8_t *customization,
    size_t         customization_length,
    const uint8_t *message,
    size_t         message_length,
    uint8_t       *output,
    size_t         output_length
)
{
    uint32_t       control_word;
    celer_status_t status;

    if ((output_length == 0U) || (customization_length > CELER_PL_ASCON_CXOF_MAX_BYTES)) {
        return CELER_ERR_INVALID;
    }
    if (output == NULL) {
        return CELER_ERR_NULL;
    }
    if ((customization_length > 0U) && (customization == NULL)) {
        return CELER_ERR_NULL;
    }
    if ((message_length > 0U) && (message == NULL)) {
        return CELER_ERR_NULL;
    }

    control_word = CONTROL_START_BIT
                 | (MODE_CXOF128 << CONTROL_MODE_SHIFT)
                 | (((uint32_t) customization_length & 0x1FFUL) << CONTROL_CUSTOM_SHIFT);
    CELER_mmio_write32(CELER_PL_ASCON_BASE + REGISTER_CONTROL, control_word);

    if (customization_length > 0U) {
        status = push_absorb_stream(customization, customization_length, 8U);
        if (status != CELER_OK) {
            CELER_PL_ASCON_zeroize();
            return status;
        }
    }

    status = push_absorb_stream(message, message_length, 8U);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
        return status;
    }

    status = run_sponge_squeeze(output, output_length, CELER_FALSE);
    if (status != CELER_OK) {
        CELER_PL_ASCON_zeroize();
    }
    return status;
}
