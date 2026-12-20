--! @file      core.vhd
--! @brief     Reusable NIST SP 800-232 Ascon core (AEAD128, Hash256, XOF128, CXOF128).
--! @see       https://doi.org/10.6028/NIST.SP.800-232
--!
--! @copyright (C) Core Labs
--!            All rights reserved.
--!
--! @author    Manoel Serafim
--! @email     manoel.serafim@proton.me
--! @github    https://github.com/manoel-serafim
--! SPDX-License-Identifier: AGPL-3.0-or-later

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.celer_ascon_package.all;

--! @brief   Platform-independent reusable Ascon cryptographic nucleus.
--! @see     NIST SP 800-232 Sections 4.1 and 5, ISO/IEC 19790:2012 Section 7.9.7, FAA AC 20-148, RTCA DO-254
--! @warning In CELER_ASCON_MODE_AEAD128_DECRYPT, plaintext streams out before final tag verification.
--!          Per NIST SP 800-232 Section 4.1.2, integrators must buffer decrypted plaintext and
--!          release it only when done = '1' and tag_verified = '1'.
--! @warning Multi-byte ports use little-endian byte order: byte k occupies (8*k+7 downto 8*k).
--! @warning Nonce reuse under the same key breaks AEAD128 confidentiality and authenticity.
entity celer_ascon_core is
    generic (
        ROUNDS_PER_CYCLE : positive := 1;
        ENABLE_AEAD128   : boolean  := true;
        ENABLE_HASH256   : boolean  := true;
        ENABLE_XOF128    : boolean  := true;
        ENABLE_CXOF128   : boolean  := true
    );
    port (
        clock                      : in  std_logic;
        reset_active_n             : in  std_logic;
        zeroize                    : in  std_logic;

        start                      : in  std_logic;
        mode                       : in  std_logic_vector(2 downto 0);
        has_associated_data        : in  std_logic;
        customization_length_bytes : in  unsigned(8 downto 0);

        key                        : in  std_logic_vector(127 downto 0);
        nonce                      : in  std_logic_vector(127 downto 0);
        expected_tag               : in  std_logic_vector(127 downto 0);

        input_data                 : in  std_logic_vector(127 downto 0);
        input_valid_bytes          : in  unsigned(4 downto 0);
        input_last                 : in  std_logic;
        input_valid                : in  std_logic;
        input_ready                : out std_logic;

        output_data                : out std_logic_vector(127 downto 0);
        output_valid_bytes         : out unsigned(4 downto 0);
        output_last                : out std_logic;
        output_valid               : out std_logic;
        output_ready               : in  std_logic;
        squeeze_continue           : in  std_logic;

        busy                       : out std_logic;
        done                       : out std_logic;
        error_invalid_config       : out std_logic;
        tag                        : out std_logic_vector(127 downto 0);
        tag_valid                  : out std_logic;
        tag_verified               : out std_logic
    );
end entity celer_ascon_core;

architecture rtl of celer_ascon_core is

    -- 16-state FSM (exact power of 2) with synthesis-enforced safe-state recovery (DO-254)
    type core_state_type is (
        STATE_IDLE,
        STATE_AEAD_INIT_PERMUTE,
        STATE_AEAD_AD_WAIT,
        STATE_AEAD_AD_PERMUTE,
        STATE_AEAD_PAYLOAD_WAIT,
        STATE_AEAD_PAYLOAD_OUTPUT,
        STATE_AEAD_PAYLOAD_PERMUTE,
        STATE_AEAD_FINAL_PERMUTE,
        STATE_CXOF_Z0_PERMUTE,
        STATE_CXOF_Z_WAIT,
        STATE_CXOF_Z_PERMUTE,
        STATE_HASH_ABSORB_WAIT,
        STATE_HASH_ABSORB_PERMUTE,
        STATE_HASH_SQUEEZE_OUTPUT,
        STATE_HASH_SQUEEZE_PERMUTE,
        STATE_ZEROIZE
    );

    -- Vendor-portable safe-FSM synthesis attributes (Vivado UG901 + Synplify/Lattice)
    attribute fsm_safe_state : string;
    attribute syn_encoding   : string;
    attribute syn_encoding of core_state_type : type is "safe,onehot";

    constant C_LAST_ROUND_INDEX      : unsigned(3 downto 0)          := to_unsigned(12 - ROUNDS_PER_CYCLE, 4);
    constant C_ROUND_STEP            : unsigned(3 downto 0)          := to_unsigned(ROUNDS_PER_CYCLE, 4);
    constant C_DOMAIN_SEPARATOR_MASK : std_logic_vector(63 downto 0) := x"8000000000000000";
    constant C_EMPTY_PAD_WORD        : std_logic_vector(63 downto 0) := x"0000000000000001";
    constant C_ENABLE_SPONGE         : boolean := ENABLE_HASH256 or ENABLE_XOF128 or ENABLE_CXOF128;

    -- Single unified 320-bit permutation/sponge state register
    signal state_reg                   : core_state_type              := STATE_IDLE;
    attribute fsm_safe_state of state_reg : signal is "reset_state";

    signal ascon_state_reg             : celer_ascon_state_type             := CELER_ASCON_STATE_ZERO;
    signal round_index_reg             : unsigned(3 downto 0)         := (others => '0');

    signal mode_reg                    : std_logic_vector(2 downto 0) := CELER_ASCON_MODE_AEAD128_ENCRYPT;
    signal has_associated_data_reg     : std_logic                    := '0';
    signal customization_remaining_reg : unsigned(8 downto 0)         := (others => '0');
    signal key_reg                     : std_logic_vector(127 downto 0) := (others => '0');
    signal expected_tag_reg            : std_logic_vector(127 downto 0) := (others => '0');

    signal phase_last_reg              : std_logic                    := '0';
    signal need_extra_pad_reg          : std_logic                    := '0';
    signal squeeze_blocks_rem_reg      : unsigned(1 downto 0)         := (others => '0');

    signal output_data_reg             : std_logic_vector(127 downto 0) := (others => '0');
    signal output_valid_bytes_reg      : unsigned(4 downto 0)         := (others => '0');
    signal output_last_reg             : std_logic                    := '0';
    signal output_valid_reg            : std_logic                    := '0';

    signal done_reg                    : std_logic                    := '0';
    signal error_invalid_config_reg    : std_logic                    := '0';
    signal tag_reg                     : std_logic_vector(127 downto 0) := (others => '0');
    signal tag_valid_reg               : std_logic                    := '0';
    signal tag_verified_reg            : std_logic                    := '0';

    -- Single shared combinational unrolled Ascon-p round datapath
    signal next_round_state            : celer_ascon_state_type;
    signal is_last_round               : std_logic;

    -- Single shared byte-valid / byte-pad decoder reused across AD, payload, CXOF Z, and Hash absorb
    signal shared_byte_valid_mask      : std_logic_vector(15 downto 0);
    signal shared_byte_pad_onehot      : std_logic_vector(15 downto 0);
    signal shared_padded_input_128     : std_logic_vector(127 downto 0);

begin

    assert (ROUNDS_PER_CYCLE = 1) or (ROUNDS_PER_CYCLE = 2) or (ROUNDS_PER_CYCLE = 4)
        report "celer_ascon_core: ROUNDS_PER_CYCLE must be 1, 2, or 4"
        severity failure;

    assert ENABLE_AEAD128 or ENABLE_HASH256 or ENABLE_XOF128 or ENABLE_CXOF128
        report "celer_ascon_core: at least one Ascon mode generic must be enabled"
        severity failure;

    next_round_state <= CELER_ASCON_rounds(ascon_state_reg, round_index_reg, ROUNDS_PER_CYCLE);
    is_last_round    <= '1' when round_index_reg = C_LAST_ROUND_INDEX else '0';

    -- Shared 16-byte valid/pad decoder driven once from input_valid_bytes
    process_byte_mask : process(input_valid_bytes, input_data)
    begin
        for byte_index in 0 to 15 loop
            if to_unsigned(byte_index, 5) < input_valid_bytes then
                shared_byte_valid_mask(byte_index) <= '1';
                shared_byte_pad_onehot(byte_index) <= '0';
                shared_padded_input_128((8 * byte_index) + 7 downto 8 * byte_index) <=
                    input_data((8 * byte_index) + 7 downto 8 * byte_index);
            elsif to_unsigned(byte_index, 5) = input_valid_bytes then
                shared_byte_valid_mask(byte_index) <= '0';
                shared_byte_pad_onehot(byte_index) <= '1';
                shared_padded_input_128((8 * byte_index) + 7 downto 8 * byte_index) <= x"01";
            else
                shared_byte_valid_mask(byte_index) <= '0';
                shared_byte_pad_onehot(byte_index) <= '0';
                shared_padded_input_128((8 * byte_index) + 7 downto 8 * byte_index) <= x"00";
            end if;
        end loop;
    end process process_byte_mask;

    busy <= '0' when state_reg = STATE_IDLE else '1';

    input_ready <= '1' when (ENABLE_AEAD128 and (state_reg = STATE_AEAD_AD_WAIT))
                         or (ENABLE_AEAD128 and (state_reg = STATE_AEAD_PAYLOAD_WAIT))
                         or (ENABLE_CXOF128 and (state_reg = STATE_CXOF_Z_WAIT))
                         or (C_ENABLE_SPONGE and (state_reg = STATE_HASH_ABSORB_WAIT)) else '0';

    output_data          <= output_data_reg;
    output_valid_bytes   <= output_valid_bytes_reg;
    output_last          <= output_last_reg;
    output_valid         <= output_valid_reg;
    done                 <= done_reg;
    error_invalid_config <= error_invalid_config_reg;
    tag                  <= tag_reg;
    tag_valid            <= tag_valid_reg;
    tag_verified         <= tag_verified_reg;

    process_core_fsm : process(clock)
        variable rate_block_128    : std_logic_vector(127 downto 0);
        variable xor_block_128     : std_logic_vector(127 downto 0);
        variable updated_rate_128  : std_logic_vector(127 downto 0);
        variable masked_output_128 : std_logic_vector(127 downto 0);
        variable length_bits_64    : unsigned(63 downto 0);
        variable invalid_16b_len   : boolean;
        variable invalid_8b_len    : boolean;
    begin
        if rising_edge(clock) then
            if (reset_active_n = '0') or (zeroize = '1') then
                state_reg                   <= STATE_IDLE;
                ascon_state_reg             <= CELER_ASCON_STATE_ZERO;
                round_index_reg             <= (others => '0');
                mode_reg                    <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
                has_associated_data_reg     <= '0';
                customization_remaining_reg <= (others => '0');
                key_reg                     <= (others => '0');
                expected_tag_reg            <= (others => '0');
                phase_last_reg              <= '0';
                need_extra_pad_reg          <= '0';
                squeeze_blocks_rem_reg      <= (others => '0');
                output_data_reg             <= (others => '0');
                output_valid_bytes_reg      <= (others => '0');
                output_last_reg             <= '0';
                output_valid_reg            <= '0';
                done_reg                    <= '0';
                error_invalid_config_reg    <= '0';
                tag_reg                     <= (others => '0');
                tag_valid_reg               <= '0';
                tag_verified_reg            <= '0';
            else
                case state_reg is
                    when STATE_IDLE =>
                        if start = '1' then
                            done_reg                 <= '0';
                            error_invalid_config_reg <= '0';
                            tag_valid_reg            <= '0';
                            tag_verified_reg         <= '0';
                            tag_reg                  <= (others => '0');
                            output_data_reg          <= (others => '0');
                            output_valid_bytes_reg   <= (others => '0');
                            output_last_reg          <= '0';
                            output_valid_reg         <= '0';
                            phase_last_reg           <= '0';
                            need_extra_pad_reg       <= '0';
                            mode_reg                 <= mode;

                            if ENABLE_AEAD128 then
                                has_associated_data_reg <= has_associated_data;
                                key_reg                 <= key;
                                expected_tag_reg        <= expected_tag;
                            end if;

                            case mode is
                                when CELER_ASCON_MODE_AEAD128_ENCRYPT | CELER_ASCON_MODE_AEAD128_DECRYPT =>
                                    if ENABLE_AEAD128 then
                                        -- NIST SP 800-232 Section 4.1: S <- Ascon-p[12](IV || K || N)
                                        ascon_state_reg(0) <= CELER_ASCON_IV_AEAD128;
                                        ascon_state_reg(1) <= key(63 downto 0);
                                        ascon_state_reg(2) <= key(127 downto 64);
                                        ascon_state_reg(3) <= nonce(63 downto 0);
                                        ascon_state_reg(4) <= nonce(127 downto 64);
                                        round_index_reg    <= to_unsigned(0, 4);
                                        state_reg          <= STATE_AEAD_INIT_PERMUTE;
                                    else
                                        error_invalid_config_reg <= '1';
                                        state_reg                <= STATE_IDLE;
                                    end if;

                                when CELER_ASCON_MODE_HASH256 =>
                                    if ENABLE_HASH256 then
                                        ascon_state_reg        <= CELER_ASCON_INIT_STATE_HASH256;
                                        squeeze_blocks_rem_reg <= to_unsigned(3, 2);
                                        state_reg              <= STATE_HASH_ABSORB_WAIT;
                                    else
                                        error_invalid_config_reg <= '1';
                                        state_reg                <= STATE_IDLE;
                                    end if;

                                when CELER_ASCON_MODE_XOF128 =>
                                    if ENABLE_XOF128 then
                                        ascon_state_reg <= CELER_ASCON_INIT_STATE_XOF128;
                                        state_reg       <= STATE_HASH_ABSORB_WAIT;
                                    else
                                        error_invalid_config_reg <= '1';
                                        state_reg                <= STATE_IDLE;
                                    end if;

                                when CELER_ASCON_MODE_CXOF128 =>
                                    if ENABLE_CXOF128 then
                                        -- Reject |Z| > 256 bytes without a 9-bit comparator carry chain
                                        if (customization_length_bytes(8) = '1') and
                                           (customization_length_bytes(7 downto 0) /= to_unsigned(0, 8)) then
                                            error_invalid_config_reg <= '1';
                                            state_reg                <= STATE_IDLE;
                                        else
                                            -- NIST SP 800-232 Section 5.3: Z0 = int64(|Z| in bits)
                                            customization_remaining_reg <= customization_length_bytes;
                                            length_bits_64              := shift_left(resize(customization_length_bytes, 64), 3);
                                            ascon_state_reg             <= CELER_ASCON_INIT_STATE_CXOF128;
                                            ascon_state_reg(0)          <= CELER_ASCON_INIT_STATE_CXOF128(0) xor std_logic_vector(length_bits_64);
                                            round_index_reg             <= to_unsigned(0, 4);
                                            state_reg                   <= STATE_CXOF_Z0_PERMUTE;
                                        end if;
                                    else
                                        error_invalid_config_reg <= '1';
                                        state_reg                <= STATE_IDLE;
                                    end if;

                                when others =>
                                    error_invalid_config_reg <= '1';
                                    state_reg                <= STATE_IDLE;
                            end case;
                        end if;

                    when STATE_AEAD_INIT_PERMUTE =>
                        if ENABLE_AEAD128 then
                            if is_last_round = '1' then
                                -- NIST SP 800-232 Section 4.1: S <- S xor (0^192 || K)
                                ascon_state_reg(0) <= next_round_state(0);
                                ascon_state_reg(1) <= next_round_state(1);
                                ascon_state_reg(2) <= next_round_state(2);
                                ascon_state_reg(3) <= next_round_state(3) xor key_reg(63 downto 0);
                                if has_associated_data_reg = '1' then
                                    ascon_state_reg(4) <= next_round_state(4) xor key_reg(127 downto 64);
                                    state_reg          <= STATE_AEAD_AD_WAIT;
                                else
                                    -- Empty AD: apply domain separation S <- S xor (0^319 || 1)
                                    ascon_state_reg(4) <= next_round_state(4) xor key_reg(127 downto 64) xor C_DOMAIN_SEPARATOR_MASK;
                                    state_reg          <= STATE_AEAD_PAYLOAD_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_AD_WAIT =>
                        if ENABLE_AEAD128 then
                            if input_valid = '1' then
                                invalid_16b_len := ((input_valid_bytes(4) = '1') and (input_valid_bytes(3 downto 0) /= "0000"))
                                                   or ((input_last = '0') and (input_valid_bytes /= to_unsigned(16, 5)));
                                if invalid_16b_len then
                                    error_invalid_config_reg <= '1';
                                    ascon_state_reg          <= CELER_ASCON_STATE_ZERO;
                                    key_reg                  <= (others => '0');
                                    state_reg                <= STATE_ZEROIZE;
                                else
                                    ascon_state_reg(0) <= ascon_state_reg(0) xor shared_padded_input_128(63 downto 0);
                                    ascon_state_reg(1) <= ascon_state_reg(1) xor shared_padded_input_128(127 downto 64);
                                    if (input_last = '1') and (input_valid_bytes(4) = '0') then
                                        phase_last_reg     <= '1';
                                        need_extra_pad_reg <= '0';
                                    else
                                        phase_last_reg     <= '0';
                                        need_extra_pad_reg <= input_last;
                                    end if;
                                    round_index_reg <= to_unsigned(4, 4);
                                    state_reg       <= STATE_AEAD_AD_PERMUTE;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_AD_PERMUTE =>
                        if ENABLE_AEAD128 then
                            if is_last_round = '1' then
                                if need_extra_pad_reg = '1' then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(0) <= next_round_state(0) xor C_EMPTY_PAD_WORD;
                                    need_extra_pad_reg <= '0';
                                    phase_last_reg     <= '1';
                                    round_index_reg    <= to_unsigned(4, 4);
                                elsif phase_last_reg = '1' then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(4) <= next_round_state(4) xor C_DOMAIN_SEPARATOR_MASK;
                                    phase_last_reg     <= '0';
                                    state_reg          <= STATE_AEAD_PAYLOAD_WAIT;
                                else
                                    ascon_state_reg <= next_round_state;
                                    state_reg       <= STATE_AEAD_AD_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_PAYLOAD_WAIT =>
                        if ENABLE_AEAD128 then
                            if input_valid = '1' then
                                invalid_16b_len := ((input_valid_bytes(4) = '1') and (input_valid_bytes(3 downto 0) /= "0000"))
                                                   or ((input_last = '0') and (input_valid_bytes /= to_unsigned(16, 5)));
                                if invalid_16b_len then
                                    error_invalid_config_reg <= '1';
                                    ascon_state_reg          <= CELER_ASCON_STATE_ZERO;
                                    key_reg                  <= (others => '0');
                                    state_reg                <= STATE_ZEROIZE;
                                else
                                    rate_block_128 := ascon_state_reg(1) & ascon_state_reg(0);
                                    xor_block_128  := rate_block_128 xor input_data;

                                    -- Unified byte-lane output masking and rate update for encrypt/decrypt (full or partial)
                                    for byte_index in 0 to 15 loop
                                        if shared_byte_valid_mask(byte_index) = '1' then
                                            masked_output_128((8 * byte_index) + 7 downto 8 * byte_index) :=
                                                xor_block_128((8 * byte_index) + 7 downto 8 * byte_index);
                                            if mode_reg = CELER_ASCON_MODE_AEAD128_ENCRYPT then
                                                updated_rate_128((8 * byte_index) + 7 downto 8 * byte_index) :=
                                                    xor_block_128((8 * byte_index) + 7 downto 8 * byte_index);
                                            else
                                                updated_rate_128((8 * byte_index) + 7 downto 8 * byte_index) :=
                                                    input_data((8 * byte_index) + 7 downto 8 * byte_index);
                                            end if;
                                        elsif shared_byte_pad_onehot(byte_index) = '1' then
                                            masked_output_128((8 * byte_index) + 7 downto 8 * byte_index) := x"00";
                                            updated_rate_128((8 * byte_index) + 7 downto 8 * byte_index)  :=
                                                rate_block_128((8 * byte_index) + 7 downto 8 * byte_index) xor x"01";
                                        else
                                            masked_output_128((8 * byte_index) + 7 downto 8 * byte_index) := x"00";
                                            updated_rate_128((8 * byte_index) + 7 downto 8 * byte_index)  :=
                                                rate_block_128((8 * byte_index) + 7 downto 8 * byte_index);
                                        end if;
                                    end loop;

                                    ascon_state_reg(0) <= updated_rate_128(63 downto 0);
                                    ascon_state_reg(1) <= updated_rate_128(127 downto 64);

                                    if (input_last = '1') and (input_valid_bytes = to_unsigned(0, 5)) then
                                        ascon_state_reg(2) <= ascon_state_reg(2) xor key_reg(63 downto 0);
                                        ascon_state_reg(3) <= ascon_state_reg(3) xor key_reg(127 downto 64);
                                        round_index_reg    <= to_unsigned(0, 4);
                                        state_reg          <= STATE_AEAD_FINAL_PERMUTE;
                                    else
                                        output_data_reg        <= masked_output_128;
                                        output_valid_bytes_reg <= input_valid_bytes;
                                        output_last_reg        <= input_last;
                                        output_valid_reg       <= '1';
                                        if (input_last = '1') and (input_valid_bytes(4) = '0') then
                                            phase_last_reg     <= '1';
                                            need_extra_pad_reg <= '0';
                                        else
                                            phase_last_reg     <= '0';
                                            need_extra_pad_reg <= input_last;
                                        end if;
                                        state_reg <= STATE_AEAD_PAYLOAD_OUTPUT;
                                    end if;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_PAYLOAD_OUTPUT =>
                        if ENABLE_AEAD128 then
                            if output_ready = '1' then
                                output_valid_reg <= '0';
                                if phase_last_reg = '1' then
                                    -- NIST SP 800-232 Section 4.1: S <- Ascon-p[12](S xor (0^128 || K || 0^64))
                                    ascon_state_reg(2) <= ascon_state_reg(2) xor key_reg(63 downto 0);
                                    ascon_state_reg(3) <= ascon_state_reg(3) xor key_reg(127 downto 64);
                                    round_index_reg    <= to_unsigned(0, 4);
                                    state_reg          <= STATE_AEAD_FINAL_PERMUTE;
                                else
                                    round_index_reg <= to_unsigned(4, 4);
                                    state_reg       <= STATE_AEAD_PAYLOAD_PERMUTE;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_PAYLOAD_PERMUTE =>
                        if ENABLE_AEAD128 then
                            if is_last_round = '1' then
                                if need_extra_pad_reg = '1' then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(0) <= next_round_state(0) xor C_EMPTY_PAD_WORD;
                                    ascon_state_reg(2) <= next_round_state(2) xor key_reg(63 downto 0);
                                    ascon_state_reg(3) <= next_round_state(3) xor key_reg(127 downto 64);
                                    need_extra_pad_reg <= '0';
                                    round_index_reg    <= to_unsigned(0, 4);
                                    state_reg          <= STATE_AEAD_FINAL_PERMUTE;
                                else
                                    ascon_state_reg <= next_round_state;
                                    state_reg       <= STATE_AEAD_PAYLOAD_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_AEAD_FINAL_PERMUTE =>
                        if ENABLE_AEAD128 then
                            if is_last_round = '1' then
                                -- NIST SP 800-232 Section 4.1: T <- S[192:319] xor K
                                tag_reg(63 downto 0)   <= next_round_state(3) xor key_reg(63 downto 0);
                                tag_reg(127 downto 64) <= next_round_state(4) xor key_reg(127 downto 64);
                                tag_valid_reg          <= '1';
                                -- Zeroize state and key; expected_tag is compared and zeroized in STATE_ZEROIZE
                                ascon_state_reg        <= CELER_ASCON_STATE_ZERO;
                                key_reg                <= (others => '0');
                                state_reg              <= STATE_ZEROIZE;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_CXOF_Z0_PERMUTE =>
                        if ENABLE_CXOF128 then
                            if is_last_round = '1' then
                                if customization_remaining_reg = to_unsigned(0, 9) then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(0) <= next_round_state(0) xor C_EMPTY_PAD_WORD;
                                    phase_last_reg     <= '1';
                                    need_extra_pad_reg <= '0';
                                    round_index_reg    <= to_unsigned(0, 4);
                                    state_reg          <= STATE_CXOF_Z_PERMUTE;
                                else
                                    ascon_state_reg <= next_round_state;
                                    state_reg       <= STATE_CXOF_Z_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_CXOF_Z_WAIT =>
                        if ENABLE_CXOF128 then
                            if input_valid = '1' then
                                invalid_8b_len := (input_valid_bytes > to_unsigned(8, 5))
                                                  or ((input_last = '0') and (input_valid_bytes /= to_unsigned(8, 5)))
                                                  or ((input_last = '1') and (resize(input_valid_bytes, 9) /= customization_remaining_reg))
                                                  or ((input_last = '0') and (customization_remaining_reg <= to_unsigned(8, 9)));
                                if invalid_8b_len then
                                    error_invalid_config_reg <= '1';
                                    ascon_state_reg          <= CELER_ASCON_STATE_ZERO;
                                    state_reg                <= STATE_ZEROIZE;
                                else
                                    ascon_state_reg(0)          <= ascon_state_reg(0) xor shared_padded_input_128(63 downto 0);
                                    customization_remaining_reg <= customization_remaining_reg - resize(input_valid_bytes, 9);
                                    if (input_last = '1') and (input_valid_bytes(3) = '0') then
                                        phase_last_reg     <= '1';
                                        need_extra_pad_reg <= '0';
                                    else
                                        phase_last_reg     <= '0';
                                        need_extra_pad_reg <= input_last;
                                    end if;
                                    round_index_reg <= to_unsigned(0, 4);
                                    state_reg       <= STATE_CXOF_Z_PERMUTE;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_CXOF_Z_PERMUTE =>
                        if ENABLE_CXOF128 then
                            if is_last_round = '1' then
                                if need_extra_pad_reg = '1' then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(0) <= next_round_state(0) xor C_EMPTY_PAD_WORD;
                                    need_extra_pad_reg <= '0';
                                    phase_last_reg     <= '1';
                                    round_index_reg    <= to_unsigned(0, 4);
                                elsif phase_last_reg = '1' then
                                    ascon_state_reg <= next_round_state;
                                    phase_last_reg  <= '0';
                                    state_reg       <= STATE_HASH_ABSORB_WAIT;
                                else
                                    ascon_state_reg <= next_round_state;
                                    state_reg       <= STATE_CXOF_Z_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_HASH_ABSORB_WAIT =>
                        if C_ENABLE_SPONGE then
                            if input_valid = '1' then
                                invalid_8b_len := (input_valid_bytes > to_unsigned(8, 5))
                                                  or ((input_last = '0') and (input_valid_bytes /= to_unsigned(8, 5)));
                                if invalid_8b_len then
                                    error_invalid_config_reg <= '1';
                                    ascon_state_reg          <= CELER_ASCON_STATE_ZERO;
                                    state_reg                <= STATE_ZEROIZE;
                                else
                                    ascon_state_reg(0) <= ascon_state_reg(0) xor shared_padded_input_128(63 downto 0);
                                    if (input_last = '1') and (input_valid_bytes(3) = '0') then
                                        phase_last_reg     <= '1';
                                        need_extra_pad_reg <= '0';
                                    else
                                        phase_last_reg     <= '0';
                                        need_extra_pad_reg <= input_last;
                                    end if;
                                    round_index_reg <= to_unsigned(0, 4);
                                    state_reg       <= STATE_HASH_ABSORB_PERMUTE;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_HASH_ABSORB_PERMUTE =>
                        if C_ENABLE_SPONGE then
                            if is_last_round = '1' then
                                if need_extra_pad_reg = '1' then
                                    ascon_state_reg    <= next_round_state;
                                    ascon_state_reg(0) <= next_round_state(0) xor C_EMPTY_PAD_WORD;
                                    need_extra_pad_reg <= '0';
                                    phase_last_reg     <= '1';
                                    round_index_reg    <= to_unsigned(0, 4);
                                elsif phase_last_reg = '1' then
                                    ascon_state_reg        <= next_round_state;
                                    phase_last_reg         <= '0';
                                    output_data_reg        <= x"0000000000000000" & next_round_state(0);
                                    output_valid_bytes_reg <= to_unsigned(8, 5);
                                    output_last_reg        <= '0';
                                    output_valid_reg       <= '1';
                                    if ENABLE_HASH256 and (mode_reg = CELER_ASCON_MODE_HASH256) then
                                        squeeze_blocks_rem_reg <= to_unsigned(3, 2);
                                    end if;
                                    state_reg <= STATE_HASH_SQUEEZE_OUTPUT;
                                else
                                    ascon_state_reg <= next_round_state;
                                    state_reg       <= STATE_HASH_ABSORB_WAIT;
                                end if;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_HASH_SQUEEZE_OUTPUT =>
                        if C_ENABLE_SPONGE then
                            if output_ready = '1' then
                                output_valid_reg <= '0';
                                if ENABLE_HASH256 and (mode_reg = CELER_ASCON_MODE_HASH256) then
                                    if squeeze_blocks_rem_reg = to_unsigned(0, 2) then
                                        ascon_state_reg <= CELER_ASCON_STATE_ZERO;
                                        state_reg       <= STATE_ZEROIZE;
                                    else
                                        round_index_reg <= to_unsigned(0, 4);
                                        state_reg       <= STATE_HASH_SQUEEZE_PERMUTE;
                                    end if;
                                elsif ENABLE_XOF128 or ENABLE_CXOF128 then
                                    if squeeze_continue = '1' then
                                        round_index_reg <= to_unsigned(0, 4);
                                        state_reg       <= STATE_HASH_SQUEEZE_PERMUTE;
                                    else
                                        ascon_state_reg <= CELER_ASCON_STATE_ZERO;
                                        state_reg       <= STATE_ZEROIZE;
                                    end if;
                                else
                                    ascon_state_reg <= CELER_ASCON_STATE_ZERO;
                                    state_reg       <= STATE_ZEROIZE;
                                end if;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_HASH_SQUEEZE_PERMUTE =>
                        if C_ENABLE_SPONGE then
                            if is_last_round = '1' then
                                ascon_state_reg        <= next_round_state;
                                output_data_reg        <= x"0000000000000000" & next_round_state(0);
                                output_valid_bytes_reg <= to_unsigned(8, 5);
                                output_valid_reg       <= '1';
                                if ENABLE_HASH256 and (mode_reg = CELER_ASCON_MODE_HASH256) then
                                    if squeeze_blocks_rem_reg = to_unsigned(1, 2) then
                                        output_last_reg        <= '1';
                                        squeeze_blocks_rem_reg <= to_unsigned(0, 2);
                                    else
                                        output_last_reg        <= '0';
                                        squeeze_blocks_rem_reg <= squeeze_blocks_rem_reg - 1;
                                    end if;
                                else
                                    output_last_reg <= '0';
                                end if;
                                state_reg <= STATE_HASH_SQUEEZE_OUTPUT;
                            else
                                ascon_state_reg <= next_round_state;
                                round_index_reg <= round_index_reg + C_ROUND_STEP;
                            end if;
                        else
                            state_reg <= STATE_IDLE;
                        end if;

                    when STATE_ZEROIZE =>
                        -- Pipelined tag comparison and final SSP zeroization (ISO/IEC 19790:2012 Section 7.9.7)
                        if ENABLE_AEAD128 and (error_invalid_config_reg = '0') and
                           (mode_reg = CELER_ASCON_MODE_AEAD128_DECRYPT) then
                            tag_verified_reg <= CELER_ASCON_constant_time_equal_128(tag_reg, expected_tag_reg);
                        else
                            tag_verified_reg <= '0';
                        end if;
                        ascon_state_reg  <= CELER_ASCON_STATE_ZERO;
                        key_reg          <= (others => '0');
                        expected_tag_reg <= (others => '0');
                        if error_invalid_config_reg = '0' then
                            done_reg <= '1';
                        end if;
                        state_reg <= STATE_IDLE;
                end case;
            end if;
        end if;
    end process process_core_fsm;

end architecture rtl;
