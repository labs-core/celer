--! @file      core.vhd
--! @brief     NIST SP 800-232 Known-Answer and DO-254 branch-coverage testbench for celer_ascon_core and celer_ascon_permutation.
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
use work.celer_tb_kat.all;

--! @brief Standalone verification testbench for celer_ascon_core and celer_ascon_permutation (T1..T10).
--! @see   NIST SP 800-232, RTCA DO-254 Section 6.2, FAA AC 20-148
entity tb_celer_ascon_core is
    generic (
        CORE_ROUNDS_PER_CYCLE : positive := 1
    );
end entity tb_celer_ascon_core;

architecture simulation of tb_celer_ascon_core is

    constant C_CLOCK_PERIOD : time := 10 ns;

    signal clock                      : std_logic := '0';
    signal reset_active_n             : std_logic := '0';
    signal simulation_done            : boolean   := false;

    -- Primary core DUT signals (all modes enabled, configurable ROUNDS_PER_CYCLE)
    signal zeroize                    : std_logic := '0';
    signal start                      : std_logic := '0';
    signal mode                       : std_logic_vector(2 downto 0) := CELER_ASCON_MODE_AEAD128_ENCRYPT;
    signal has_associated_data        : std_logic := '0';
    signal customization_length_bytes : unsigned(8 downto 0) := (others => '0');
    signal key                        : std_logic_vector(127 downto 0) := (others => '0');
    signal nonce                      : std_logic_vector(127 downto 0) := (others => '0');
    signal expected_tag               : std_logic_vector(127 downto 0) := (others => '0');
    signal input_data                 : std_logic_vector(127 downto 0) := (others => '0');
    signal input_valid_bytes          : unsigned(4 downto 0) := (others => '0');
    signal input_last                 : std_logic := '0';
    signal input_valid                : std_logic := '0';
    signal input_ready                : std_logic;
    signal output_data                : std_logic_vector(127 downto 0);
    signal output_valid_bytes         : unsigned(4 downto 0);
    signal output_last                : std_logic;
    signal output_valid               : std_logic;
    signal output_ready               : std_logic := '1';
    signal squeeze_continue           : std_logic := '0';
    signal busy                       : std_logic;
    signal done                       : std_logic;
    signal error_invalid_config       : std_logic;
    signal tag                        : std_logic_vector(127 downto 0);
    signal tag_valid                  : std_logic;
    signal tag_verified               : std_logic;

    -- Standalone permutation DUT signals (ROUNDS_PER_CYCLE = 2)
    signal perm_zeroize               : std_logic := '0';
    signal perm_start                 : std_logic := '0';
    signal perm_rounds_is_8           : std_logic := '0';
    signal perm_state_in              : celer_ascon_state_type := CELER_ASCON_STATE_ZERO;
    signal perm_state_out             : celer_ascon_state_type;
    signal perm_busy                  : std_logic;
    signal perm_done                  : std_logic;

    -- Mode-restricted DUT #1: Hash256 only (DO-254 disabled-mode verification)
    signal hash_only_start            : std_logic := '0';
    signal hash_only_mode             : std_logic_vector(2 downto 0) := CELER_ASCON_MODE_HASH256;
    signal hash_only_in_last          : std_logic := '0';
    signal hash_only_in_valid         : std_logic := '0';
    signal hash_only_in_ready         : std_logic;
    signal hash_only_out_data         : std_logic_vector(127 downto 0);
    signal hash_only_out_valid        : std_logic;
    signal hash_only_out_ready        : std_logic := '0';
    signal hash_only_busy             : std_logic;
    signal hash_only_done             : std_logic;
    signal hash_only_error            : std_logic;

    -- Mode-restricted DUT #2: AEAD128 only (DO-254 disabled-mode verification)
    signal aead_only_start            : std_logic := '0';
    signal aead_only_mode             : std_logic_vector(2 downto 0) := CELER_ASCON_MODE_AEAD128_ENCRYPT;
    signal aead_only_key              : std_logic_vector(127 downto 0) := (others => '0');
    signal aead_only_nonce            : std_logic_vector(127 downto 0) := (others => '0');
    signal aead_only_in_last          : std_logic := '0';
    signal aead_only_in_valid         : std_logic := '0';
    signal aead_only_in_ready         : std_logic;
    signal aead_only_busy             : std_logic;
    signal aead_only_done             : std_logic;
    signal aead_only_error            : std_logic;
    signal aead_only_tag              : std_logic_vector(127 downto 0);
    signal aead_only_tag_valid        : std_logic;

begin

    clock <= not clock after C_CLOCK_PERIOD / 2 when not simulation_done else '0';

    core_under_test : entity work.celer_ascon_core
        generic map (
            ROUNDS_PER_CYCLE => CORE_ROUNDS_PER_CYCLE
        )
        port map (
            clock                      => clock,
            reset_active_n             => reset_active_n,
            zeroize                    => zeroize,
            start                      => start,
            mode                       => mode,
            has_associated_data        => has_associated_data,
            customization_length_bytes => customization_length_bytes,
            key                        => key,
            nonce                      => nonce,
            expected_tag               => expected_tag,
            input_data                 => input_data,
            input_valid_bytes          => input_valid_bytes,
            input_last                 => input_last,
            input_valid                => input_valid,
            input_ready                => input_ready,
            output_data                => output_data,
            output_valid_bytes         => output_valid_bytes,
            output_last                => output_last,
            output_valid               => output_valid,
            output_ready               => output_ready,
            squeeze_continue           => squeeze_continue,
            busy                       => busy,
            done                       => done,
            error_invalid_config       => error_invalid_config,
            tag                        => tag,
            tag_valid                  => tag_valid,
            tag_verified               => tag_verified
        );

    permutation_under_test : entity work.celer_ascon_permutation
        generic map (
            ROUNDS_PER_CYCLE => 2
        )
        port map (
            clock          => clock,
            reset_active_n => reset_active_n,
            zeroize        => perm_zeroize,
            start          => perm_start,
            rounds_is_8    => perm_rounds_is_8,
            state_in       => perm_state_in,
            state_out      => perm_state_out,
            busy           => perm_busy,
            done           => perm_done
        );

    core_hash_only : entity work.celer_ascon_core
        generic map (
            ROUNDS_PER_CYCLE => 2,
            ENABLE_AEAD128   => false,
            ENABLE_HASH256   => true,
            ENABLE_XOF128    => false,
            ENABLE_CXOF128   => false
        )
        port map (
            clock                      => clock,
            reset_active_n             => reset_active_n,
            zeroize                    => '0',
            start                      => hash_only_start,
            mode                       => hash_only_mode,
            has_associated_data        => '0',
            customization_length_bytes => (others => '0'),
            key                        => (others => '0'),
            nonce                      => (others => '0'),
            expected_tag               => (others => '0'),
            input_data                 => (others => '0'),
            input_valid_bytes          => (others => '0'),
            input_last                 => hash_only_in_last,
            input_valid                => hash_only_in_valid,
            input_ready                => hash_only_in_ready,
            output_data                => hash_only_out_data,
            output_valid_bytes         => open,
            output_last                => open,
            output_valid               => hash_only_out_valid,
            output_ready               => hash_only_out_ready,
            squeeze_continue           => '0',
            busy                       => hash_only_busy,
            done                       => hash_only_done,
            error_invalid_config       => hash_only_error,
            tag                        => open,
            tag_valid                  => open,
            tag_verified               => open
        );

    core_aead_only : entity work.celer_ascon_core
        generic map (
            ROUNDS_PER_CYCLE => 2,
            ENABLE_AEAD128   => true,
            ENABLE_HASH256   => false,
            ENABLE_XOF128    => false,
            ENABLE_CXOF128   => false
        )
        port map (
            clock                      => clock,
            reset_active_n             => reset_active_n,
            zeroize                    => '0',
            start                      => aead_only_start,
            mode                       => aead_only_mode,
            has_associated_data        => '0',
            customization_length_bytes => (others => '0'),
            key                        => aead_only_key,
            nonce                      => aead_only_nonce,
            expected_tag               => (others => '0'),
            input_data                 => (others => '0'),
            input_valid_bytes          => (others => '0'),
            input_last                 => aead_only_in_last,
            input_valid                => aead_only_in_valid,
            input_ready                => aead_only_in_ready,
            output_data                => open,
            output_valid_bytes         => open,
            output_last                => open,
            output_valid               => open,
            output_ready               => '1',
            squeeze_continue           => '0',
            busy                       => aead_only_busy,
            done                       => aead_only_done,
            error_invalid_config       => aead_only_error,
            tag                        => aead_only_tag,
            tag_valid                  => aead_only_tag_valid,
            tag_verified               => open
        );

    process_stimulus : process

        procedure feed_blocks(
            constant payload_bytes  : in celer_tb_byte_buffer_type;
            constant payload_length : in natural;
            constant rate_bytes     : in positive
        ) is
            variable offset      : natural := 0;
            variable remaining   : natural := payload_length;
            variable chunk_bytes : natural;
            variable is_last     : std_logic;
        begin
            if payload_length = 0 then
                loop
                    wait until rising_edge(clock);
                    exit when input_ready = '1';
                end loop;
                input_data        <= (others => '0');
                input_valid_bytes <= to_unsigned(0, 5);
                input_last        <= '1';
                input_valid       <= '1';
                wait until rising_edge(clock);
                input_valid       <= '0';
                input_last        <= '0';
                return;
            end if;

            while remaining > 0 loop
                if remaining > rate_bytes then
                    chunk_bytes := rate_bytes;
                    is_last     := '0';
                else
                    chunk_bytes := remaining;
                    is_last     := '1';
                end if;

                input_data        <= CELER_TB_bytes_to_le128(payload_bytes, offset, chunk_bytes);
                input_valid_bytes <= to_unsigned(chunk_bytes, 5);
                input_last        <= is_last;
                input_valid       <= '1';
                loop
                    wait until rising_edge(clock);
                    exit when input_ready = '1';
                end loop;
                input_valid <= '0';
                input_last  <= '0';

                offset    := offset + chunk_bytes;
                remaining := remaining - chunk_bytes;
            end loop;
        end procedure feed_blocks;

        procedure push_invalid_block(
            constant valid_bytes : in natural;
            constant is_last     : in std_logic;
            constant label_text  : in string
        ) is
        begin
            loop
                wait until rising_edge(clock);
                exit when input_ready = '1';
            end loop;
            input_data        <= (others => '0');
            input_valid_bytes <= to_unsigned(valid_bytes, 5);
            input_last        <= is_last;
            input_valid       <= '1';
            wait until rising_edge(clock);
            input_valid       <= '0';
            input_last        <= '0';
            -- Wait 2 cycles for STATE_ZEROIZE -> STATE_IDLE transition
            wait until rising_edge(clock);
            wait until rising_edge(clock);
            assert error_invalid_config = '1' and busy = '0' and done = '0'
                report label_text & " FAIL: invalid block length was not rejected"
                severity failure;
        end procedure push_invalid_block;

        procedure run_aead_case(
            constant test_label     : in string;
            constant key_hex        : in string;
            constant nonce_hex      : in string;
            constant associated_hex : in string;
            constant plaintext_hex  : in string;
            constant ct_and_tag_hex : in string
        ) is
            constant ad_len        : natural             := associated_hex'length / 2;
            constant pt_len        : natural             := plaintext_hex'length / 2;
            constant ad_bytes      : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(associated_hex);
            constant pt_bytes      : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(plaintext_hex);
            constant full_ct_bytes : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(ct_and_tag_hex);
            variable expected_ct   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable observed_ct   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable observed_pt   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable expected_t    : std_logic_vector(127 downto 0);
            variable offset        : natural;
            variable remaining     : natural;
            variable chunk_bytes   : natural;
            variable is_last       : std_logic;
        begin
            if pt_len > 0 then
                for byte_index in 0 to pt_len - 1 loop
                    expected_ct(byte_index) := full_ct_bytes(byte_index);
                end loop;
            end if;
            expected_t := CELER_TB_bytes_to_le128(full_ct_bytes, pt_len, 16);

            -- 1. Encryption check (NIST SP 800-232 Section 4.1.1)
            mode         <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
            key          <= CELER_TB_hex_to_le128(key_hex);
            nonce        <= CELER_TB_hex_to_le128(nonce_hex);
            expected_tag <= (others => '0');
            if ad_len > 0 then
                has_associated_data <= '1';
            else
                has_associated_data <= '0';
            end if;
            output_ready <= '1';
            start        <= '1';
            wait until rising_edge(clock);
            start        <= '0';

            if ad_len > 0 then
                feed_blocks(ad_bytes, ad_len, 16);
            end if;

            if pt_len = 0 then
                feed_blocks(pt_bytes, 0, 16);
            else
                offset    := 0;
                remaining := pt_len;
                while remaining > 0 loop
                    if remaining > 16 then
                        chunk_bytes := 16;
                        is_last     := '0';
                    else
                        chunk_bytes := remaining;
                        is_last     := '1';
                    end if;
                    input_data        <= CELER_TB_bytes_to_le128(pt_bytes, offset, chunk_bytes);
                    input_valid_bytes <= to_unsigned(chunk_bytes, 5);
                    input_last        <= is_last;
                    input_valid       <= '1';
                    loop
                        wait until rising_edge(clock);
                        exit when input_ready = '1';
                    end loop;
                    input_valid <= '0';
                    input_last  <= '0';

                    loop
                        wait until rising_edge(clock);
                        exit when output_valid = '1';
                    end loop;
                    assert to_integer(output_valid_bytes) = chunk_bytes
                        report test_label & " ENC FAIL: output_valid_bytes mismatch" severity failure;
                    for byte_index in 0 to chunk_bytes - 1 loop
                        observed_ct(offset + byte_index) :=
                            output_data((8 * byte_index) + 7 downto 8 * byte_index);
                    end loop;

                    offset    := offset + chunk_bytes;
                    remaining := remaining - chunk_bytes;
                end loop;
            end if;

            loop
                wait until rising_edge(clock);
                exit when done = '1';
            end loop;
            assert error_invalid_config = '0' report test_label & " ENC FAIL: unexpected error" severity failure;
            assert tag_valid = '1' report test_label & " ENC FAIL: tag_valid not asserted" severity failure;
            assert tag = expected_t report test_label & " ENC FAIL: tag mismatch" severity failure;
            if pt_len > 0 then
                for byte_index in 0 to pt_len - 1 loop
                    assert observed_ct(byte_index) = expected_ct(byte_index)
                        report test_label & " ENC FAIL: ciphertext mismatch" severity failure;
                end loop;
            end if;

            -- 2. Decryption + tag verification check (NIST SP 800-232 Section 4.1.2)
            mode         <= CELER_ASCON_MODE_AEAD128_DECRYPT;
            key          <= CELER_TB_hex_to_le128(key_hex);
            nonce        <= CELER_TB_hex_to_le128(nonce_hex);
            expected_tag <= expected_t;
            if ad_len > 0 then
                has_associated_data <= '1';
            else
                has_associated_data <= '0';
            end if;
            start <= '1';
            wait until rising_edge(clock);
            start <= '0';

            if ad_len > 0 then
                feed_blocks(ad_bytes, ad_len, 16);
            end if;

            if pt_len = 0 then
                feed_blocks(pt_bytes, 0, 16);
            else
                offset    := 0;
                remaining := pt_len;
                while remaining > 0 loop
                    if remaining > 16 then
                        chunk_bytes := 16;
                        is_last     := '0';
                    else
                        chunk_bytes := remaining;
                        is_last     := '1';
                    end if;
                    input_data        <= CELER_TB_bytes_to_le128(expected_ct, offset, chunk_bytes);
                    input_valid_bytes <= to_unsigned(chunk_bytes, 5);
                    input_last        <= is_last;
                    input_valid       <= '1';
                    loop
                        wait until rising_edge(clock);
                        exit when input_ready = '1';
                    end loop;
                    input_valid <= '0';
                    input_last  <= '0';

                    loop
                        wait until rising_edge(clock);
                        exit when output_valid = '1';
                    end loop;
                    for byte_index in 0 to chunk_bytes - 1 loop
                        observed_pt(offset + byte_index) :=
                            output_data((8 * byte_index) + 7 downto 8 * byte_index);
                    end loop;

                    offset    := offset + chunk_bytes;
                    remaining := remaining - chunk_bytes;
                end loop;
            end if;

            loop
                wait until rising_edge(clock);
                exit when done = '1';
            end loop;
            assert tag_verified = '1' report test_label & " DEC FAIL: tag_verified should be 1" severity failure;
            if pt_len > 0 then
                for byte_index in 0 to pt_len - 1 loop
                    assert observed_pt(byte_index) = pt_bytes(byte_index)
                        report test_label & " DEC FAIL: recovered plaintext mismatch" severity failure;
                end loop;
            end if;
        end procedure run_aead_case;

        procedure run_sponge_case(
            constant test_label        : in string;
            constant target_mode       : in std_logic_vector(2 downto 0);
            constant message_hex       : in string;
            constant customization_hex : in string;
            constant expected_md_hex   : in string;
            constant backpressure_wait : in natural := 0
        ) is
            constant msg_len        : natural             := message_hex'length / 2;
            constant custom_len     : natural             := customization_hex'length / 2;
            constant total_out      : natural             := expected_md_hex'length / 2;
            constant msg_bytes      : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(message_hex);
            constant custom_bytes   : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(customization_hex);
            constant expected_bytes : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(expected_md_hex);
            variable observed_bytes : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable out_offset     : natural := 0;
            variable copy_count     : natural;
            variable blocks_needed  : natural;
        begin
            blocks_needed := (total_out + 7) / 8;

            mode                       <= target_mode;
            customization_length_bytes <= to_unsigned(custom_len, 9);
            output_ready               <= '0';
            squeeze_continue           <= '0';
            start                      <= '1';
            wait until rising_edge(clock);
            start                      <= '0';

            if (target_mode = CELER_ASCON_MODE_CXOF128) and (custom_len > 0) then
                feed_blocks(custom_bytes, custom_len, 8);
            end if;

            feed_blocks(msg_bytes, msg_len, 8);

            for block_index in 0 to blocks_needed - 1 loop
                loop
                    wait until rising_edge(clock);
                    exit when output_valid = '1';
                end loop;

                -- Optional R-style backpressure stability verification
                for stall_cycle in 1 to backpressure_wait loop
                    wait until rising_edge(clock);
                    assert output_valid = '1'
                        report test_label & " FAIL: output_valid dropped during backpressure" severity failure;
                end loop;

                if (total_out - out_offset) >= 8 then
                    copy_count := 8;
                else
                    copy_count := total_out - out_offset;
                end if;
                for byte_index in 0 to copy_count - 1 loop
                    observed_bytes(out_offset + byte_index) :=
                        output_data((8 * byte_index) + 7 downto 8 * byte_index);
                end loop;
                out_offset := out_offset + copy_count;

                if block_index < (blocks_needed - 1) then
                    squeeze_continue <= '1';
                else
                    squeeze_continue <= '0';
                    if target_mode = CELER_ASCON_MODE_HASH256 then
                        assert output_last = '1'
                            report test_label & " FAIL: output_last missing on Hash256 block 4" severity failure;
                    end if;
                end if;

                output_ready <= '1';
                wait until rising_edge(clock);
                output_ready     <= '0';
                squeeze_continue <= '0';
            end loop;

            loop
                wait until rising_edge(clock);
                exit when done = '1';
            end loop;
            assert error_invalid_config = '0' report test_label & " FAIL: unexpected error" severity failure;

            for byte_index in 0 to total_out - 1 loop
                assert observed_bytes(byte_index) = expected_bytes(byte_index)
                    report test_label & " FAIL: digest byte mismatch at index " & integer'image(byte_index)
                    severity failure;
            end loop;
        end procedure run_sponge_case;

        variable init_state      : celer_ascon_state_type;
        variable expected_p8     : celer_ascon_state_type;
        variable hash_only_obs   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
        constant C_HASH0_EXP     : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer("0B3BE5850F2F6B98CAF29F8FDEA89B64A1FA70AA249B8F839BD53BAA304D92B2");
    begin
        -- T1: Active-low reset & clean idle state (DO-254 / FIPS 140-3)
        reset_active_n <= '0';
        for wait_cycle in 0 to 3 loop
            wait until rising_edge(clock);
        end loop;
        assert busy = '0' and done = '0' and output_valid = '0' and tag_valid = '0' and error_invalid_config = '0'
            report "T1 FAIL: core outputs not cleared during reset" severity failure;
        reset_active_n <= '1';
        wait until rising_edge(clock);

        -- T2: Standalone ascon_permutation (p[12], p[8], and mid-permutation zeroize)
        init_state    := CELER_ASCON_STATE_ZERO;
        init_state(0) := CELER_ASCON_IV_HASH256;
        perm_state_in    <= init_state;
        perm_rounds_is_8 <= '0';
        perm_start       <= '1';
        wait until rising_edge(clock);
        perm_start       <= '0';
        loop
            wait until rising_edge(clock);
            exit when perm_done = '1';
        end loop;
        assert perm_state_out = CELER_ASCON_INIT_STATE_HASH256
            report "T2 FAIL: Ascon-p[12](IV_HASH256||0) mismatch" severity failure;

        init_state(0) := CELER_ASCON_IV_XOF128;
        perm_state_in <= init_state;
        perm_start    <= '1';
        wait until rising_edge(clock);
        perm_start    <= '0';
        loop
            wait until rising_edge(clock);
            exit when perm_done = '1';
        end loop;
        assert perm_state_out = CELER_ASCON_INIT_STATE_XOF128
            report "T2 FAIL: Ascon-p[12](IV_XOF128||0) mismatch" severity failure;

        init_state(0) := CELER_ASCON_IV_CXOF128;
        perm_state_in <= init_state;
        perm_start    <= '1';
        wait until rising_edge(clock);
        perm_start    <= '0';
        loop
            wait until rising_edge(clock);
            exit when perm_done = '1';
        end loop;
        assert perm_state_out = CELER_ASCON_INIT_STATE_CXOF128
            report "T2 FAIL: Ascon-p[12](IV_CXOF128||0) mismatch" severity failure;

        -- Verify Ascon-p[8] (rounds 4..11) against pure package reference
        expected_p8 := CELER_ASCON_INIT_STATE_HASH256;
        for round_i in 4 to 11 loop
            expected_p8 := CELER_ASCON_round(expected_p8, CELER_ASCON_round_constant(to_unsigned(round_i, 4)));
        end loop;
        perm_state_in    <= CELER_ASCON_INIT_STATE_HASH256;
        perm_rounds_is_8 <= '1';
        perm_start       <= '1';
        wait until rising_edge(clock);
        perm_start       <= '0';
        loop
            wait until rising_edge(clock);
            exit when perm_done = '1';
        end loop;
        assert perm_state_out = expected_p8
            report "T2 FAIL: Ascon-p[8] mismatch" severity failure;

        -- Verify mid-permutation synchronous zeroize clears state and busy
        perm_rounds_is_8 <= '0';
        perm_start       <= '1';
        wait until rising_edge(clock);
        perm_start       <= '0';
        wait until rising_edge(clock);
        assert perm_busy = '1' report "T2 FAIL: permutation not busy after start" severity failure;
        perm_zeroize <= '1';
        wait until rising_edge(clock);
        perm_zeroize <= '0';
        wait until rising_edge(clock);
        assert perm_busy = '0' and perm_done = '0' and perm_state_out = CELER_ASCON_STATE_ZERO
            report "T2 FAIL: permutation zeroize did not clear state" severity failure;

        -- T3 & T4: NIST SP 800-232 Ascon-AEAD128 Encrypt + Decrypt KATs (0B, partial, exact-16B, multi-block)
        run_aead_case("AEAD[0]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "", "", "4427D64B8E1E1451FC445960F0839BB0");

        run_aead_case("AEAD[1]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "00", "", "103AB79D913A0321287715A979BB8585");

        run_aead_case("AEAD[16]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F", "", "B747D3235E971C20D00DCF87406938FD");

        run_aead_case("AEAD[33]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "", "00", "E79F58F1F541FC51B5D438F8E1DD03F147");

        run_aead_case("AEAD[34]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "00", "00", "25EB4B700ED4AC8517DCBA20F673292230");

        run_aead_case("AEAD[49]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F", "00", "6AF88FDEC9275574DDA9C51F390C301A4F");

        run_aead_case("AEAD[550]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F101112131415",
            "000102030405060708090A0B0C0D0E0F",
            "368D61A8D488E8FB0F9F57D79350E353C9B63AF867F1531E87D661795CCAC05C");

        -- Negative tag verification check (1-bit flip in expected_tag must clear tag_verified)
        mode                <= CELER_ASCON_MODE_AEAD128_DECRYPT;
        key                 <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        nonce               <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        expected_tag        <= CELER_TB_hex_to_le128("4527D64B8E1E1451FC445960F0839BB0"); -- bit 0 flipped vs AEAD[0]
        has_associated_data <= '0';
        output_ready        <= '1';
        start               <= '1';
        wait until rising_edge(clock);
        start               <= '0';
        feed_blocks(CELER_TB_BYTE_BUFFER_ZERO, 0, 16);
        loop
            wait until rising_edge(clock);
            exit when done = '1';
        end loop;
        assert tag_valid = '1' and tag_verified = '0'
            report "T4 NEGATIVE FAIL: forged tag was erroneously accepted" severity failure;

        -- T5: NIST SP 800-232 Ascon-Hash256 KATs (including backpressure on output_ready)
        run_sponge_case("HASH[0]",  CELER_ASCON_MODE_HASH256, "", "",
            "0B3BE5850F2F6B98CAF29F8FDEA89B64A1FA70AA249B8F839BD53BAA304D92B2", 3);
        run_sponge_case("HASH[1]",  CELER_ASCON_MODE_HASH256, "00", "",
            "0728621035AF3ED2BCA03BF6FDE900F9456F5330E4B5EE23E7F6A1E70291BC80", 0);
        run_sponge_case("HASH[7]",  CELER_ASCON_MODE_HASH256, "00010203040506", "",
            "3E4D273BA69B3B9C53216107E88B75CDBEEDBCBF8FAF0219C3928AB62B116577", 0);
        run_sponge_case("HASH[8]",  CELER_ASCON_MODE_HASH256, "0001020304050607", "",
            "B88E497AE8E6FB641B87EF622EB8F2FCA0ED95383F7FFEBE167ACF1099BA764F", 0);
        run_sponge_case("HASH[9]",  CELER_ASCON_MODE_HASH256, "000102030405060708", "",
            "94269C30E0296E1EC86655041841823EFA1927F520FD58C8E9BCE6197878C1A6", 0);
        run_sponge_case("HASH[17]", CELER_ASCON_MODE_HASH256, "000102030405060708090A0B0C0D0E0F10", "",
            "F149E99DD0F429599BB89B8079BF3F4DCA3F298EFEFCF9B1EA16FE84F9B8B6E2", 0);

        -- T6: NIST SP 800-232 Ascon-XOF128 KATs (arbitrary squeeze lengths)
        run_sponge_case("XOF[0]",  CELER_ASCON_MODE_XOF128, "", "",
            "473D5E6164F58B39DFD84A", 0);
        run_sponge_case("XOF[2]",  CELER_ASCON_MODE_XOF128, "0001", "",
            "A05383077AF971D3830BD37E7B981497A773D441DB077C6494CC73125953846EB6427FBA4CD308FF90A1", 0);
        run_sponge_case("XOF[8]",  CELER_ASCON_MODE_XOF128, "0001020304050607", "",
            "8D1886F5D3EC4AF8D15B44BC62B74DA6EA91BC28FB82F9C34079B5ED6E38B6C951803D7DFB3C5E512A0EF5E4060062A6FD067F9C73EF9BEE527411BDA67F", 0);
        run_sponge_case("XOF[17]", CELER_ASCON_MODE_XOF128, "000102030405060708090A0B0C0D0E0F10", "",
            "233AF64F97CA9BD97BAE06270571E572", 0);

        -- T7: NIST SP 800-232 Ascon-CXOF128 KATs (empty Z, partial Z, exact-8B Z, message + Z)
        run_sponge_case("CXOF[0]",   CELER_ASCON_MODE_CXOF128, "", "",
            "4F50159EF70BB3DAD8807E034EAEBD44C4FA2CBBC8CF1F05511AB66CDCC52990", 0);
        run_sponge_case("CXOF[1]",   CELER_ASCON_MODE_CXOF128, "", "00",
            "6A6FDABD0ACD0B7F98084ADC7EC592789D670305C3B030BAB7F590353515EA95", 0);
        run_sponge_case("CXOF[8]",   CELER_ASCON_MODE_CXOF128, "", "0001020304050607",
            "18A2BD4477B9CDE1614D05B4613653B277D930F8CC92783CB30E2E272C062A6A", 0);
        run_sponge_case("CXOF[35]",  CELER_ASCON_MODE_CXOF128, "00", "0001",
            "A2D81B2645733271FF0D09FAB921FAC04D099258F8BCDC08F4D01021C3B0DD40", 0);
        run_sponge_case("CXOF[100]", CELER_ASCON_MODE_CXOF128, "000102", "00",
            "08595D9B5F7DB1544927CE5F05CEC35D0119F339BEB015598803251B4D1B56A8", 0);

        -- T8: Defensive config rejection & synchronous zeroization recovery
        mode  <= "111";
        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        wait until rising_edge(clock);
        assert error_invalid_config = '1' and busy = '0' and done = '0'
            report "T8 FAIL: invalid mode not rejected" severity failure;

        mode                       <= CELER_ASCON_MODE_CXOF128;
        customization_length_bytes <= to_unsigned(257, 9);
        start                      <= '1';
        wait until rising_edge(clock);
        start                      <= '0';
        wait until rising_edge(clock);
        assert error_invalid_config = '1' and busy = '0' and done = '0'
            report "T8 FAIL: CXOF |Z| > 256 not rejected" severity failure;

        -- Launch AEAD and abort mid-permutation with zeroize='1', then verify clean recovery
        mode                <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
        key                 <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        nonce               <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        has_associated_data <= '0';
        start               <= '1';
        wait until rising_edge(clock);
        start               <= '0';
        wait until rising_edge(clock);
        assert busy = '1' report "T8 FAIL: core did not become busy" severity failure;

        zeroize <= '1';
        wait until rising_edge(clock);
        zeroize <= '0';
        wait until rising_edge(clock);
        assert busy = '0' and done = '0' and tag = x"00000000000000000000000000000000"
            report "T8 FAIL: zeroize did not clear core" severity failure;

        -- T9: Runtime invalid block-length rejection across all 4 input wait states (DO-254 branch coverage)
        -- T9a: STATE_AEAD_AD_WAIT (>16 bytes, and non-final partial block)
        mode                <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
        has_associated_data <= '1';
        start               <= '1';
        wait until rising_edge(clock);
        start               <= '0';
        push_invalid_block(17, '1', "T9a-1 AEAD AD >16B");

        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(8, '0', "T9a-2 AEAD AD non-final partial");

        -- T9b: STATE_AEAD_PAYLOAD_WAIT (>16 bytes, and non-final partial block)
        has_associated_data <= '0';
        start               <= '1';
        wait until rising_edge(clock);
        start               <= '0';
        push_invalid_block(17, '1', "T9b-1 AEAD PAYLOAD >16B");

        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(5, '0', "T9b-2 AEAD PAYLOAD non-final partial");

        -- T9c: STATE_CXOF_Z_WAIT (>8B, final length mismatch, and non-final when remaining <= 8)
        mode                       <= CELER_ASCON_MODE_CXOF128;
        customization_length_bytes <= to_unsigned(4, 9);
        start                      <= '1';
        wait until rising_edge(clock);
        start                      <= '0';
        push_invalid_block(9, '1', "T9c-1 CXOF Z >8B");

        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(3, '1', "T9c-2 CXOF Z final mismatch");

        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(8, '0', "T9c-3 CXOF Z non-final when remaining <= 8");

        -- T9d: STATE_HASH_ABSORB_WAIT (>8B, and non-final partial block)
        mode  <= CELER_ASCON_MODE_HASH256;
        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(9, '1', "T9d-1 HASH >8B");

        start <= '1';
        wait until rising_edge(clock);
        start <= '0';
        push_invalid_block(4, '0', "T9d-2 HASH non-final partial");

        -- Post-error recovery check on primary DUT
        run_aead_case("AEAD[560]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F101112131415161718191A1B1C1D1E1F",
            "000102030405060708090A0B0C0D0E0F",
            "4C086D27A3B51A2333CFC7F22172A9BC6D0EACE132FB02D26512DEF99D3AA62E");

        run_aead_case("AEAD[580]",
            "000102030405060708090A0B0C0D0E0F", "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F101112",
            "000102030405060708090A0B0C0D0E0F10",
            "64AC72120E66A202433C618208B281F92987643DD59BD26F57C017368D058F9FDF");

        -- T10: Mode-restricted generic configurations (DO-254 deactivated-mode verification)
        -- T10a: core_hash_only rejects disabled modes (AEAD, XOF, CXOF) and executes HASH[0]
        hash_only_mode  <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
        hash_only_start <= '1';
        wait until rising_edge(clock);
        hash_only_start <= '0';
        wait until rising_edge(clock);
        assert hash_only_error = '1' and hash_only_busy = '0'
            report "T10a FAIL: hash-only core did not reject AEAD128" severity failure;

        hash_only_mode  <= CELER_ASCON_MODE_XOF128;
        hash_only_start <= '1';
        wait until rising_edge(clock);
        hash_only_start <= '0';
        wait until rising_edge(clock);
        assert hash_only_error = '1' and hash_only_busy = '0'
            report "T10a FAIL: hash-only core did not reject XOF128" severity failure;

        hash_only_mode  <= CELER_ASCON_MODE_CXOF128;
        hash_only_start <= '1';
        wait until rising_edge(clock);
        hash_only_start <= '0';
        wait until rising_edge(clock);
        assert hash_only_error = '1' and hash_only_busy = '0'
            report "T10a FAIL: hash-only core did not reject CXOF128" severity failure;

        hash_only_mode  <= CELER_ASCON_MODE_HASH256;
        hash_only_start <= '1';
        wait until rising_edge(clock);
        hash_only_start <= '0';
        loop
            wait until rising_edge(clock);
            exit when hash_only_in_ready = '1';
        end loop;
        hash_only_in_last  <= '1';
        hash_only_in_valid <= '1';
        wait until rising_edge(clock);
        hash_only_in_valid <= '0';
        hash_only_in_last  <= '0';
        for blk in 0 to 3 loop
            loop
                wait until rising_edge(clock);
                exit when hash_only_out_valid = '1';
            end loop;
            for b in 0 to 7 loop
                hash_only_obs((blk * 8) + b) := hash_only_out_data((8 * b) + 7 downto 8 * b);
            end loop;
            hash_only_out_ready <= '1';
            wait until rising_edge(clock);
            hash_only_out_ready <= '0';
        end loop;
        loop
            wait until rising_edge(clock);
            exit when hash_only_done = '1';
        end loop;
        for b in 0 to 31 loop
            assert hash_only_obs(b) = C_HASH0_EXP(b)
                report "T10a FAIL: hash-only core HASH[0] mismatch" severity failure;
        end loop;

        -- T10b: core_aead_only rejects disabled modes (HASH, XOF, CXOF) and executes AEAD[0]
        aead_only_mode  <= CELER_ASCON_MODE_HASH256;
        aead_only_start <= '1';
        wait until rising_edge(clock);
        aead_only_start <= '0';
        wait until rising_edge(clock);
        assert aead_only_error = '1' and aead_only_busy = '0'
            report "T10b FAIL: aead-only core did not reject HASH256" severity failure;

        aead_only_mode  <= CELER_ASCON_MODE_XOF128;
        aead_only_start <= '1';
        wait until rising_edge(clock);
        aead_only_start <= '0';
        wait until rising_edge(clock);
        assert aead_only_error = '1' and aead_only_busy = '0'
            report "T10b FAIL: aead-only core did not reject XOF128" severity failure;

        aead_only_mode  <= CELER_ASCON_MODE_CXOF128;
        aead_only_start <= '1';
        wait until rising_edge(clock);
        aead_only_start <= '0';
        wait until rising_edge(clock);
        assert aead_only_error = '1' and aead_only_busy = '0'
            report "T10b FAIL: aead-only core did not reject CXOF128" severity failure;

        aead_only_mode  <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
        aead_only_key   <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        aead_only_nonce <= CELER_TB_hex_to_le128("000102030405060708090A0B0C0D0E0F");
        aead_only_start <= '1';
        wait until rising_edge(clock);
        aead_only_start <= '0';
        loop
            wait until rising_edge(clock);
            exit when aead_only_in_ready = '1';
        end loop;
        aead_only_in_last  <= '1';
        aead_only_in_valid <= '1';
        wait until rising_edge(clock);
        aead_only_in_valid <= '0';
        aead_only_in_last  <= '0';
        loop
            wait until rising_edge(clock);
            exit when aead_only_done = '1';
        end loop;
        assert aead_only_tag_valid = '1' and aead_only_tag = CELER_TB_hex_to_le128("4427D64B8E1E1451FC445960F0839BB0")
            report "T10b FAIL: aead-only core AEAD[0] tag mismatch" severity failure;

        report "PASS: tb_celer_ascon_core (ROUNDS_PER_CYCLE=" & integer'image(CORE_ROUNDS_PER_CYCLE) &
               ", T1..T10 NIST SP 800-232 + DO-254 coverage passed)" severity note;
        simulation_done <= true;
        wait;
    end process process_stimulus;

end architecture simulation;
