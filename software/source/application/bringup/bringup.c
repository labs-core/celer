/**
 * @file      bringup.c
 * @brief     Zynq-7020 platform bring-up self-test (PL probe, PL Ascon KATs, UART echo).
 * @see       NIST SP 800-232
 *
 * @copyright (C) Core Labs
 *            All rights reserved.
 *
 * @author    Manoel Serafim
 * @email     manoel.serafim@proton.me
 * @github    https://github.com/manoel-serafim
 * SPDX-License-Identifier: AGPL-3.0-or-later
 */
#include "celer/application/hook.h"
#include "celer/uart/uart1.h"
#include "celer/pl/probe.h"
#include "celer/pl/ascon.h"
#include "standard/types.h"

static bool_t buffers_equal(const uint8_t *left, const uint8_t *right, size_t length)
{
    uint8_t difference = 0U;
    size_t  index;

    for (index = 0U; index < length; index++) {
        difference |= (uint8_t) (left[index] ^ right[index]);
    }
    return (difference == 0U) ? CELER_TRUE : CELER_FALSE;
}

static bool_t buffer_is_zero(const uint8_t *buffer, size_t length)
{
    uint8_t accumulator = 0U;
    size_t  index;

    for (index = 0U; index < length; index++) {
        accumulator |= buffer[index];
    }
    return (accumulator == 0U) ? CELER_TRUE : CELER_FALSE;
}

static void run_pl_selftest(void)
{
    uint32_t identifier  = CELER_PL_PROBE_id();
    uint32_t version     = CELER_PL_PROBE_version();
    uint64_t cycle_start = CELER_PL_PROBE_cycles();
    uint32_t passed      = 1U;

    (void) CELER_UART1_puts("\n[celer] Zynq-7020 PlutoSky-R1 bare-metal bringup\n");
    (void) CELER_UART1_puts("[pl]    ID      = ");
    CELER_UART1_put_hex32(identifier);
    (void) CELER_UART1_puts(identifier == CELER_PL_PROBE_MAGIC ? " (OK: CELR)\n" : " (FAIL)\n");
    if (identifier != CELER_PL_PROBE_MAGIC) {
        passed = 0U;
    }

    (void) CELER_UART1_puts("[pl]    VERSION = ");
    CELER_UART1_put_hex32(version);
    (void) CELER_UART1_puts(version == CELER_PL_PROBE_VERSION ? " (OK)\n" : " (FAIL)\n");
    if (version != CELER_PL_PROBE_VERSION) {
        passed = 0U;
    }

    CELER_PL_PROBE_set_scratch(0xDEADBEEFUL);
    uint32_t scratch = CELER_PL_PROBE_get_scratch();
    (void) CELER_UART1_puts("[pl]    SCRATCH = ");
    CELER_UART1_put_hex32(scratch);
    (void) CELER_UART1_puts(scratch == 0xDEADBEEFUL ? " (OK)\n" : " (FAIL)\n");
    if (scratch != 0xDEADBEEFUL) {
        passed = 0U;
    }

    uint32_t xor_result = CELER_PL_PROBE_xor(0xA5A55A5AUL, 0x0F0FF0F0UL);
    (void) CELER_UART1_puts("[pl]    XOR     = ");
    CELER_UART1_put_hex32(xor_result);
    (void) CELER_UART1_puts(xor_result == 0xAAAAAAAAUL ? " (OK)\n" : " (FAIL)\n");
    if (xor_result != 0xAAAAAAAAUL) {
        passed = 0U;
    }

    uint64_t cycle_end = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[pl]    CYCLES  = ");
    CELER_UART1_put_hex64(cycle_start);
    (void) CELER_UART1_puts(" -> ");
    CELER_UART1_put_hex64(cycle_end);
    (void) CELER_UART1_puts(cycle_end > cycle_start ? " (OK)\n" : " (FAIL)\n");
    if (cycle_end <= cycle_start) {
        passed = 0U;
    }

    (void) CELER_UART1_puts(passed != 0U ? "[celer] PROBE SELFTEST: PASS\n" : "[celer] PROBE SELFTEST: FAIL\n");
}

static void run_ascon_selftest(void)
{
    /* NIST SP 800-232 AEAD[580] vector */
    static const uint8_t key[16] = {
        0x00U, 0x01U, 0x02U, 0x03U, 0x04U, 0x05U, 0x06U, 0x07U,
        0x08U, 0x09U, 0x0AU, 0x0BU, 0x0CU, 0x0DU, 0x0EU, 0x0FU
    };
    static const uint8_t nonce[16] = {
        0x00U, 0x01U, 0x02U, 0x03U, 0x04U, 0x05U, 0x06U, 0x07U,
        0x08U, 0x09U, 0x0AU, 0x0BU, 0x0CU, 0x0DU, 0x0EU, 0x0FU
    };
    static const uint8_t associated_data[19] = {
        0x00U, 0x01U, 0x02U, 0x03U, 0x04U, 0x05U, 0x06U, 0x07U,
        0x08U, 0x09U, 0x0AU, 0x0BU, 0x0CU, 0x0DU, 0x0EU, 0x0FU,
        0x10U, 0x11U, 0x12U
    };
    static const uint8_t plaintext[17] = {
        0x00U, 0x01U, 0x02U, 0x03U, 0x04U, 0x05U, 0x06U, 0x07U,
        0x08U, 0x09U, 0x0AU, 0x0BU, 0x0CU, 0x0DU, 0x0EU, 0x0FU,
        0x10U
    };
    static const uint8_t expected_ciphertext[17] = {
        0x64U, 0xACU, 0x72U, 0x12U, 0x0EU, 0x66U, 0xA2U, 0x02U,
        0x43U, 0x3CU, 0x61U, 0x82U, 0x08U, 0xB2U, 0x81U, 0xF9U,
        0x29U
    };
    static const uint8_t expected_tag[16] = {
        0x87U, 0x64U, 0x3DU, 0xD5U, 0x9BU, 0xD2U, 0x6FU, 0x57U,
        0xC0U, 0x17U, 0x36U, 0x8DU, 0x05U, 0x8FU, 0x9FU, 0xDFU
    };

    /* NIST SP 800-232 HASH[17] expected digest */
    static const uint8_t expected_hash[32] = {
        0xF1U, 0x49U, 0xE9U, 0x9DU, 0xD0U, 0xF4U, 0x29U, 0x59U,
        0x9BU, 0xB8U, 0x9BU, 0x80U, 0x79U, 0xBFU, 0x3FU, 0x4DU,
        0xCAU, 0x3FU, 0x29U, 0x8EU, 0xFEU, 0xFCU, 0xF9U, 0xB1U,
        0xEAU, 0x16U, 0xFEU, 0x84U, 0xF9U, 0xB8U, 0xB6U, 0xE2U
    };

    /* NIST SP 800-232 XOF[2] expected 41-byte output */
    static const uint8_t expected_xof[41] = {
        0xA0U, 0x53U, 0x83U, 0x07U, 0x7AU, 0xF9U, 0x71U, 0xD3U,
        0x83U, 0x0BU, 0xD3U, 0x7EU, 0x7BU, 0x98U, 0x14U, 0x97U,
        0xA7U, 0x73U, 0xD4U, 0x41U, 0xDBU, 0x07U, 0x7CU, 0x64U,
        0x94U, 0xCCU, 0x73U, 0x12U, 0x59U, 0x53U, 0x84U, 0x6EU,
        0xB6U, 0x42U, 0x7FU, 0xBAU, 0x4CU, 0xD3U, 0x08U, 0xFFU,
        0x90U
    };

    /* NIST SP 800-232 CXOF[100] expected 32-byte output (Z = {0x00}, M = {0x00, 0x01, 0x02}) */
    static const uint8_t customization_z[1] = { 0x00U };
    static const uint8_t expected_cxof[32] = {
        0x08U, 0x59U, 0x5DU, 0x9BU, 0x5FU, 0x7DU, 0xB1U, 0x54U,
        0x49U, 0x27U, 0xCEU, 0x5FU, 0x05U, 0xCEU, 0xC3U, 0x5DU,
        0x01U, 0x19U, 0xF3U, 0x39U, 0xBEU, 0xB0U, 0x15U, 0x59U,
        0x88U, 0x03U, 0x25U, 0x1BU, 0x4DU, 0x1BU, 0x56U, 0xA8U
    };

    uint8_t        ciphertext[17];
    uint8_t        recovered[17];
    uint8_t        tag[16];
    uint8_t        forged_tag[16];
    uint8_t        digest[32];
    uint8_t        xof_output[41];
    uint8_t        cxof_output[32];
    uint32_t       identifier = CELER_PL_ASCON_id();
    uint32_t       version    = CELER_PL_ASCON_version();
    uint32_t       rounds     = CELER_PL_ASCON_rounds_per_cycle();
    uint32_t       passed     = 1U;
    uint64_t       t0;
    uint64_t       t1;
    celer_status_t status;
    size_t         index;

    (void) CELER_UART1_puts("[ascon] ID      = ");
    CELER_UART1_put_hex32(identifier);
    (void) CELER_UART1_puts(identifier == CELER_PL_ASCON_MAGIC ? " (OK: ASCN)\n" : " (FAIL)\n");
    if (identifier != CELER_PL_ASCON_MAGIC) {
        passed = 0U;
    }

    (void) CELER_UART1_puts("[ascon] VERSION = ");
    CELER_UART1_put_hex32(version);
    (void) CELER_UART1_puts(" ROUNDS/CYC = ");
    CELER_UART1_put_hex32(rounds);
    (void) CELER_UART1_puts(version == CELER_PL_ASCON_VERSION ? " (OK)\n" : " (FAIL)\n");
    if (version != CELER_PL_ASCON_VERSION) {
        passed = 0U;
    }

    /* 1. AEAD128 encrypt */
    t0     = CELER_PL_PROBE_cycles();
    status = CELER_PL_ASCON_AEAD128_encrypt(
        key, nonce, associated_data, sizeof(associated_data),
        plaintext, sizeof(plaintext), ciphertext, tag
    );
    t1 = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[ascon] AEAD128 ENC  cycles=");
    CELER_UART1_put_hex64(t1 - t0);
    if ((status == CELER_OK) &&
        (buffers_equal(ciphertext, expected_ciphertext, sizeof(expected_ciphertext)) == CELER_TRUE) &&
        (buffers_equal(tag, expected_tag, sizeof(expected_tag)) == CELER_TRUE)) {
        (void) CELER_UART1_puts(" (OK)\n");
    } else {
        (void) CELER_UART1_puts(" (FAIL)\n");
        passed = 0U;
    }

    /* 2. AEAD128 decrypt (valid tag) */
    t0     = CELER_PL_PROBE_cycles();
    status = CELER_PL_ASCON_AEAD128_decrypt(
        key, nonce, associated_data, sizeof(associated_data),
        ciphertext, sizeof(ciphertext), tag, recovered
    );
    t1 = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[ascon] AEAD128 DEC  cycles=");
    CELER_UART1_put_hex64(t1 - t0);
    if ((status == CELER_OK) &&
        (buffers_equal(recovered, plaintext, sizeof(plaintext)) == CELER_TRUE)) {
        (void) CELER_UART1_puts(" (OK)\n");
    } else {
        (void) CELER_UART1_puts(" (FAIL)\n");
        passed = 0U;
    }

    /* 3. AEAD128 decrypt (forged tag must fail and zeroize plaintext buffer) */
    for (index = 0U; index < sizeof(forged_tag); index++) {
        forged_tag[index] = tag[index];
    }
    forged_tag[15] ^= 0x01U;
    status = CELER_PL_ASCON_AEAD128_decrypt(
        key, nonce, associated_data, sizeof(associated_data),
        ciphertext, sizeof(ciphertext), forged_tag, recovered
    );
    (void) CELER_UART1_puts("[ascon] AEAD128 AUTH ");
    if ((status == CELER_ERR_AUTH) && (buffer_is_zero(recovered, sizeof(recovered)) == CELER_TRUE)) {
        (void) CELER_UART1_puts("(OK: forged tag rejected & scrubbed)\n");
    } else {
        (void) CELER_UART1_puts("(FAIL)\n");
        passed = 0U;
    }

    /* 4. Hash256 */
    t0     = CELER_PL_PROBE_cycles();
    status = CELER_PL_ASCON_HASH256_digest(plaintext, sizeof(plaintext), digest);
    t1     = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[ascon] HASH256      cycles=");
    CELER_UART1_put_hex64(t1 - t0);
    if ((status == CELER_OK) &&
        (buffers_equal(digest, expected_hash, sizeof(expected_hash)) == CELER_TRUE)) {
        (void) CELER_UART1_puts(" (OK)\n");
    } else {
        (void) CELER_UART1_puts(" (FAIL)\n");
        passed = 0U;
    }

    /* 5. XOF128 */
    t0     = CELER_PL_PROBE_cycles();
    status = CELER_PL_ASCON_XOF128_squeeze(plaintext, 2U, xof_output, sizeof(xof_output));
    t1     = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[ascon] XOF128       cycles=");
    CELER_UART1_put_hex64(t1 - t0);
    if ((status == CELER_OK) &&
        (buffers_equal(xof_output, expected_xof, sizeof(expected_xof)) == CELER_TRUE)) {
        (void) CELER_UART1_puts(" (OK)\n");
    } else {
        (void) CELER_UART1_puts(" (FAIL)\n");
        passed = 0U;
    }

    /* 6. CXOF128 */
    t0     = CELER_PL_PROBE_cycles();
    status = CELER_PL_ASCON_CXOF128_squeeze(customization_z, sizeof(customization_z), plaintext, 3U, cxof_output, sizeof(cxof_output));
    t1     = CELER_PL_PROBE_cycles();
    (void) CELER_UART1_puts("[ascon] CXOF128      cycles=");
    CELER_UART1_put_hex64(t1 - t0);
    if ((status == CELER_OK) &&
        (buffers_equal(cxof_output, expected_cxof, sizeof(expected_cxof)) == CELER_TRUE)) {
        (void) CELER_UART1_puts(" (OK)\n");
    } else {
        (void) CELER_UART1_puts(" (FAIL)\n");
        passed = 0U;
    }

    (void) CELER_UART1_puts(passed != 0U ? "[celer] ASCON SELFTEST: PASS\n" : "[celer] ASCON SELFTEST: FAIL\n");
    (void) CELER_UART1_puts("[celer] Type keys to echo (press 'r' to re-run tests):\n");
}

void CELER_application_hook(void)
{
    if (CELER_UART1_init() != CELER_OK) {
        for (;;) {
        }
    }
    run_pl_selftest();
    run_ascon_selftest();

    for (;;) {
        char received_character = 0;
        if (CELER_UART1_getc_try(&received_character) == CELER_TRUE) {
            if (received_character == 'r') {
                run_pl_selftest();
                run_ascon_selftest();
            } else {
                (void) CELER_UART1_putc(received_character);
            }
        }
    }
}
