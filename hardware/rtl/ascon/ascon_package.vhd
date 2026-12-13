--! @file      ascon_package.vhd
--! @brief     NIST SP 800-232 Ascon shared constants, state types, and pure round primitives.
--! @see       https://doi.org/10.6028/NIST.SP.800-232
--! @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
--! @author    Manoel Serafim
--! SPDX-License-Identifier: AGPL-3.0-or-later

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

--! @brief Platform-independent NIST SP 800-232 Ascon definitions (VHDL-93/2008 subset).
--! @see   NIST SP 800-232 Section 3, FAA AC 20-148, RTCA DO-254
package ascon_package is

    type ascon_state_type is array (0 to 4) of std_logic_vector(63 downto 0);
    type ascon_round_constants_type is array (0 to 11) of std_logic_vector(7 downto 0);

    constant ASCON_STATE_ZERO : ascon_state_type := (others => (others => '0'));

    constant ASCON_MODE_AEAD128_ENCRYPT : std_logic_vector(2 downto 0) := "000";
    constant ASCON_MODE_AEAD128_DECRYPT : std_logic_vector(2 downto 0) := "001";
    constant ASCON_MODE_HASH256         : std_logic_vector(2 downto 0) := "010";
    constant ASCON_MODE_XOF128          : std_logic_vector(2 downto 0) := "011";
    constant ASCON_MODE_CXOF128         : std_logic_vector(2 downto 0) := "100";

    -- NIST SP 800-232 Section 5.3: |Z| <= 2048 bits (256 bytes)
    constant ASCON_CXOF_MAX_CUSTOMIZATION_BYTES : natural := 256;

    -- NIST SP 800-232 Section 3.2 Table 5: C[0..11] = Const[4..15]
    constant ASCON_ROUND_CONSTANTS : ascon_round_constants_type := (
        0  => x"F0", 1  => x"E1", 2  => x"D2", 3  => x"C3",
        4  => x"B4", 5  => x"A5", 6  => x"96", 7  => x"87",
        8  => x"78", 9  => x"69", 10 => x"5A", 11 => x"4B"
    );

    -- NIST SP 800-232 Appendix B (64-bit little-endian integer encoding)
    constant ASCON_IV_AEAD128 : std_logic_vector(63 downto 0) := x"00001000808C0001";
    constant ASCON_IV_HASH256 : std_logic_vector(63 downto 0) := x"0000080100CC0002";
    constant ASCON_IV_XOF128  : std_logic_vector(63 downto 0) := x"0000080000CC0003";
    constant ASCON_IV_CXOF128 : std_logic_vector(63 downto 0) := x"0000080000CC0004";

    -- Precomputed Ascon-p[12](IV || 0^256) initial states (eliminates 12 init rounds)
    constant ASCON_INIT_STATE_HASH256 : ascon_state_type := (
        0 => x"9B1E5494E934D681",
        1 => x"4BC3A01E333751D2",
        2 => x"AE65396C6B34B81A",
        3 => x"3C7FD4A4D56A4DB3",
        4 => x"1A5C464906C5976D"
    );

    constant ASCON_INIT_STATE_XOF128 : ascon_state_type := (
        0 => x"DA82CE768D9447EB",
        1 => x"CC7CE6C75F1EF969",
        2 => x"E7508FD780085631",
        3 => x"0EE0EA53416B58CC",
        4 => x"E0547524DB6F0BDE"
    );

    constant ASCON_INIT_STATE_CXOF128 : ascon_state_type := (
        0 => x"675527C2A0E8DE03",
        1 => x"43D12D7DC0377BBC",
        2 => x"E9901DEC426E81B5",
        3 => x"2AB14907720780B6",
        4 => x"8F3F1D02D432BC46"
    );

    function ascon_rotate_right (
        word       : std_logic_vector(63 downto 0);
        shift_bits : positive
    ) return std_logic_vector;

    --! @brief     Compute NIST SP 800-232 Table 5 round constant algebraically: C[r] = (not r) & r.
    --! @see       NIST SP 800-232 Section 3.2 Table 5
    --! @param[in] round_index  4-bit round index in 0..11.
    --! @return    8-bit round constant.
    function ascon_round_constant (
        round_index : unsigned(3 downto 0)
    ) return std_logic_vector;

    --! @brief     Execute one Ascon-p round (p_C, p_S, p_L).
    --! @see       NIST SP 800-232 Sections 3.2, 3.3, and 3.4
    --! @param[in] state_in        Input 320-bit state.
    --! @param[in] round_constant  8-bit round constant.
    --! @return    Updated 320-bit state.
    function ascon_round (
        state_in       : ascon_state_type;
        round_constant : std_logic_vector(7 downto 0)
    ) return ascon_state_type;

    --! @brief     Execute ROUNDS_COUNT consecutive Ascon-p rounds starting at aligned start_round.
    --! @see       NIST SP 800-232 Section 3
    --! @param[in] state_in      Input 320-bit state.
    --! @param[in] start_round   Aligned 4-bit starting round index (multiple of rounds_count).
    --! @param[in] rounds_count  Number of rounds to unroll (1, 2, or 4).
    --! @return    Updated 320-bit state after rounds_count rounds.
    function ascon_rounds (
        state_in     : ascon_state_type;
        start_round  : unsigned(3 downto 0);
        rounds_count : positive
    ) return ascon_state_type;

    function ascon_pad_64 (
        block_data  : std_logic_vector(63 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector;

    function ascon_pad_128 (
        block_data  : std_logic_vector(127 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector;

    function ascon_mask_128 (
        block_data  : std_logic_vector(127 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector;

    --! @brief     Constant-time 128-bit authentication tag comparison.
    --! @see       NIST SP 800-232 Section 4.1.2, ISO/IEC 19790:2012 Section 7.9
    --! @param[in] computed_tag  Computed 128-bit tag.
    --! @param[in] expected_tag  Expected 128-bit tag.
    --! @return    '1' if all 128 bits match, '0' otherwise.
    function ascon_constant_time_equal_128 (
        computed_tag : std_logic_vector(127 downto 0);
        expected_tag : std_logic_vector(127 downto 0)
    ) return std_logic;

end package ascon_package;

package body ascon_package is

    function ascon_rotate_right (
        word       : std_logic_vector(63 downto 0);
        shift_bits : positive
    ) return std_logic_vector is
    begin
        return word(shift_bits - 1 downto 0) & word(63 downto shift_bits);
    end function ascon_rotate_right;

    function ascon_round_constant (
        round_index : unsigned(3 downto 0)
    ) return std_logic_vector is
        variable constant_byte : std_logic_vector(7 downto 0);
    begin
        constant_byte(7 downto 4) := std_logic_vector(not round_index);
        constant_byte(3 downto 0) := std_logic_vector(round_index);
        return constant_byte;
    end function ascon_round_constant;

    function ascon_round (
        state_in       : ascon_state_type;
        round_constant : std_logic_vector(7 downto 0)
    ) return ascon_state_type is
        variable word_0     : std_logic_vector(63 downto 0);
        variable word_1     : std_logic_vector(63 downto 0);
        variable word_2     : std_logic_vector(63 downto 0);
        variable word_3     : std_logic_vector(63 downto 0);
        variable word_4     : std_logic_vector(63 downto 0);
        variable chi_0      : std_logic_vector(63 downto 0);
        variable chi_1      : std_logic_vector(63 downto 0);
        variable chi_2      : std_logic_vector(63 downto 0);
        variable chi_3      : std_logic_vector(63 downto 0);
        variable chi_4      : std_logic_vector(63 downto 0);
        variable sub_0      : std_logic_vector(63 downto 0);
        variable sub_1      : std_logic_vector(63 downto 0);
        variable sub_2      : std_logic_vector(63 downto 0);
        variable sub_3      : std_logic_vector(63 downto 0);
        variable sub_4      : std_logic_vector(63 downto 0);
        variable state_out  : ascon_state_type;
    begin
        -- p_C + p_S affine pre-mix (NIST SP 800-232 Sections 3.2 and 3.3)
        word_0 := state_in(0) xor state_in(4);
        word_1 := state_in(1);
        word_2 := state_in(2) xor state_in(1) xor (x"00000000000000" & round_constant);
        word_3 := state_in(3);
        word_4 := state_in(4) xor state_in(3);

        -- p_S chi S-box and affine post-mix (NIST SP 800-232 Section 3.3)
        chi_0 := word_0 xor ((not word_1) and word_2);
        chi_1 := word_1 xor ((not word_2) and word_3);
        chi_2 := word_2 xor ((not word_3) and word_4);
        chi_3 := word_3 xor ((not word_4) and word_0);
        chi_4 := word_4 xor ((not word_0) and word_1);

        sub_0 := chi_0 xor chi_4;
        sub_1 := chi_1 xor chi_0;
        sub_2 := not chi_2;
        sub_3 := chi_3 xor chi_2;
        sub_4 := chi_4;

        -- p_L linear diffusion layer (NIST SP 800-232 Section 3.4)
        state_out(0) := sub_0 xor ascon_rotate_right(sub_0, 19) xor ascon_rotate_right(sub_0, 28);
        state_out(1) := sub_1 xor ascon_rotate_right(sub_1, 61) xor ascon_rotate_right(sub_1, 39);
        state_out(2) := sub_2 xor ascon_rotate_right(sub_2, 1)  xor ascon_rotate_right(sub_2, 6);
        state_out(3) := sub_3 xor ascon_rotate_right(sub_3, 10) xor ascon_rotate_right(sub_3, 17);
        state_out(4) := sub_4 xor ascon_rotate_right(sub_4, 7)  xor ascon_rotate_right(sub_4, 41);

        return state_out;
    end function ascon_round;

    function ascon_rounds (
        state_in     : ascon_state_type;
        start_round  : unsigned(3 downto 0);
        rounds_count : positive
    ) return ascon_state_type is
        variable working_state : ascon_state_type;
    begin
        working_state := state_in;
        -- Aligned start_round allows bitwise OR instead of an adder per unrolled step
        for step in 0 to rounds_count - 1 loop
            working_state := ascon_round(
                working_state,
                ascon_round_constant(start_round or to_unsigned(step, 4))
            );
        end loop;
        return working_state;
    end function ascon_rounds;

    function ascon_pad_64 (
        block_data  : std_logic_vector(63 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector is
        variable padded_block : std_logic_vector(63 downto 0);
        variable byte_count   : natural;
    begin
        padded_block := (others => '0');
        byte_count   := to_integer(valid_bytes);
        for byte_index in 0 to 7 loop
            if byte_index < byte_count then
                padded_block((8 * byte_index) + 7 downto 8 * byte_index) :=
                    block_data((8 * byte_index) + 7 downto 8 * byte_index);
            elsif byte_index = byte_count then
                padded_block((8 * byte_index) + 7 downto 8 * byte_index) := x"01";
            end if;
        end loop;
        return padded_block;
    end function ascon_pad_64;

    function ascon_pad_128 (
        block_data  : std_logic_vector(127 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector is
        variable padded_block : std_logic_vector(127 downto 0);
        variable byte_count   : natural;
    begin
        padded_block := (others => '0');
        byte_count   := to_integer(valid_bytes);
        for byte_index in 0 to 15 loop
            if byte_index < byte_count then
                padded_block((8 * byte_index) + 7 downto 8 * byte_index) :=
                    block_data((8 * byte_index) + 7 downto 8 * byte_index);
            elsif byte_index = byte_count then
                padded_block((8 * byte_index) + 7 downto 8 * byte_index) := x"01";
            end if;
        end loop;
        return padded_block;
    end function ascon_pad_128;

    function ascon_mask_128 (
        block_data  : std_logic_vector(127 downto 0);
        valid_bytes : unsigned(4 downto 0)
    ) return std_logic_vector is
        variable masked_block : std_logic_vector(127 downto 0);
        variable byte_count   : natural;
    begin
        masked_block := (others => '0');
        byte_count   := to_integer(valid_bytes);
        for byte_index in 0 to 15 loop
            if byte_index < byte_count then
                masked_block((8 * byte_index) + 7 downto 8 * byte_index) :=
                    block_data((8 * byte_index) + 7 downto 8 * byte_index);
            end if;
        end loop;
        return masked_block;
    end function ascon_mask_128;

    function ascon_constant_time_equal_128 (
        computed_tag : std_logic_vector(127 downto 0);
        expected_tag : std_logic_vector(127 downto 0)
    ) return std_logic is
        constant ZERO_128 : std_logic_vector(127 downto 0) := (others => '0');
        variable diff_128 : std_logic_vector(127 downto 0);
    begin
        diff_128 := computed_tag xor expected_tag;
        if diff_128 = ZERO_128 then
            return '1';
        else
            return '0';
        end if;
    end function ascon_constant_time_equal_128;

end package body ascon_package;
