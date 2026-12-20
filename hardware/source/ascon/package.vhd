--! @file      package.vhd
--! @brief     NIST SP 800-232 Ascon shared constants, state types, and pure round primitives.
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

--! @brief Platform-independent NIST SP 800-232 Ascon definitions (strict VHDL-1993 subset).
--! @see   NIST SP 800-232 Section 3, FAA AC 20-148, RTCA DO-254
package celer_ascon_package is

    type celer_ascon_state_type is array (0 to 4) of std_logic_vector(63 downto 0);

    constant CELER_ASCON_STATE_ZERO           : celer_ascon_state_type := (others => (others => '0'));

    constant CELER_ASCON_MODE_AEAD128_ENCRYPT : std_logic_vector(2 downto 0) := "000";
    constant CELER_ASCON_MODE_AEAD128_DECRYPT : std_logic_vector(2 downto 0) := "001";
    constant CELER_ASCON_MODE_HASH256         : std_logic_vector(2 downto 0) := "010";
    constant CELER_ASCON_MODE_XOF128          : std_logic_vector(2 downto 0) := "011";
    constant CELER_ASCON_MODE_CXOF128         : std_logic_vector(2 downto 0) := "100";

    -- NIST SP 800-232 Section 5.3: |Z| <= 2048 bits (256 bytes)
    constant CELER_ASCON_CXOF_MAX_BYTES       : natural := 256;

    -- NIST SP 800-232 Appendix B (64-bit little-endian integer encoding)
    constant CELER_ASCON_IV_AEAD128           : std_logic_vector(63 downto 0) := x"00001000808C0001";
    constant CELER_ASCON_IV_HASH256           : std_logic_vector(63 downto 0) := x"0000080100CC0002";
    constant CELER_ASCON_IV_XOF128            : std_logic_vector(63 downto 0) := x"0000080000CC0003";
    constant CELER_ASCON_IV_CXOF128           : std_logic_vector(63 downto 0) := x"0000080000CC0004";

    -- Precomputed Ascon-p[12](IV || 0^256) initial states (eliminates 12 init rounds)
    constant CELER_ASCON_INIT_STATE_HASH256   : celer_ascon_state_type := (
        0 => x"9B1E5494E934D681",
        1 => x"4BC3A01E333751D2",
        2 => x"AE65396C6B34B81A",
        3 => x"3C7FD4A4D56A4DB3",
        4 => x"1A5C464906C5976D"
    );

    constant CELER_ASCON_INIT_STATE_XOF128    : celer_ascon_state_type := (
        0 => x"DA82CE768D9447EB",
        1 => x"CC7CE6C75F1EF969",
        2 => x"E7508FD780085631",
        3 => x"0EE0EA53416B58CC",
        4 => x"E0547524DB6F0BDE"
    );

    constant CELER_ASCON_INIT_STATE_CXOF128   : celer_ascon_state_type := (
        0 => x"675527C2A0E8DE03",
        1 => x"43D12D7DC0377BBC",
        2 => x"E9901DEC426E81B5",
        3 => x"2AB14907720780B6",
        4 => x"8F3F1D02D432BC46"
    );

    --! @brief     Rotate a 64-bit word right by shift_bits positions.
    function CELER_ASCON_rotate_right (
        word       : std_logic_vector(63 downto 0);
        shift_bits : positive
    ) return std_logic_vector;

    --! @brief     Compute NIST SP 800-232 Table 5 round constant algebraically: C[r] = (not r) & r.
    --! @see       NIST SP 800-232 Section 3.2 Table 5
    --! @param[in] round_index  4-bit round index in 0..11.
    --! @return    8-bit round constant.
    function CELER_ASCON_round_constant (
        round_index : unsigned(3 downto 0)
    ) return std_logic_vector;

    --! @brief     Execute one Ascon-p round (p_C, p_S, p_L).
    --! @see       NIST SP 800-232 Sections 3.2, 3.3, and 3.4
    --! @param[in] state_in        Input 320-bit state.
    --! @param[in] round_constant  8-bit round constant.
    --! @return    Updated 320-bit state.
    function CELER_ASCON_round (
        state_in       : celer_ascon_state_type;
        round_constant : std_logic_vector(7 downto 0)
    ) return celer_ascon_state_type;

    --! @brief     Execute rounds_count consecutive Ascon-p rounds starting at aligned start_round.
    --! @see       NIST SP 800-232 Section 3
    --! @param[in] state_in      Input 320-bit state.
    --! @param[in] start_round   Aligned 4-bit starting round index (multiple of rounds_count).
    --! @param[in] rounds_count  Number of rounds to unroll (1, 2, or 4).
    --! @return    Updated 320-bit state after rounds_count rounds.
    function CELER_ASCON_rounds (
        state_in     : celer_ascon_state_type;
        start_round  : unsigned(3 downto 0);
        rounds_count : positive
    ) return celer_ascon_state_type;

    --! @brief     Constant-time 128-bit authentication tag comparison.
    --! @see       NIST SP 800-232 Section 4.1.2, ISO/IEC 19790:2012 Section 7.9
    --! @param[in] computed_tag  Computed 128-bit tag.
    --! @param[in] expected_tag  Expected 128-bit tag.
    --! @return    '1' if all 128 bits match, '0' otherwise.
    function CELER_ASCON_constant_time_equal_128 (
        computed_tag : std_logic_vector(127 downto 0);
        expected_tag : std_logic_vector(127 downto 0)
    ) return std_logic;

end package celer_ascon_package;

package body celer_ascon_package is

    function CELER_ASCON_rotate_right (
        word       : std_logic_vector(63 downto 0);
        shift_bits : positive
    ) return std_logic_vector is
    begin
        return word(shift_bits - 1 downto 0) & word(63 downto shift_bits);
    end function CELER_ASCON_rotate_right;

    function CELER_ASCON_round_constant (
        round_index : unsigned(3 downto 0)
    ) return std_logic_vector is
        variable constant_byte : std_logic_vector(7 downto 0);
    begin
        constant_byte(7 downto 4) := std_logic_vector(not round_index);
        constant_byte(3 downto 0) := std_logic_vector(round_index);
        return constant_byte;
    end function CELER_ASCON_round_constant;

    function CELER_ASCON_round (
        state_in       : celer_ascon_state_type;
        round_constant : std_logic_vector(7 downto 0)
    ) return celer_ascon_state_type is
        variable word_0    : std_logic_vector(63 downto 0);
        variable word_1    : std_logic_vector(63 downto 0);
        variable word_2    : std_logic_vector(63 downto 0);
        variable word_3    : std_logic_vector(63 downto 0);
        variable word_4    : std_logic_vector(63 downto 0);
        variable chi_0     : std_logic_vector(63 downto 0);
        variable chi_1     : std_logic_vector(63 downto 0);
        variable chi_2     : std_logic_vector(63 downto 0);
        variable chi_3     : std_logic_vector(63 downto 0);
        variable chi_4     : std_logic_vector(63 downto 0);
        variable sub_0     : std_logic_vector(63 downto 0);
        variable sub_1     : std_logic_vector(63 downto 0);
        variable sub_2     : std_logic_vector(63 downto 0);
        variable sub_3     : std_logic_vector(63 downto 0);
        variable sub_4     : std_logic_vector(63 downto 0);
        variable state_out : celer_ascon_state_type;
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
        state_out(0) := sub_0 xor CELER_ASCON_rotate_right(sub_0, 19) xor CELER_ASCON_rotate_right(sub_0, 28);
        state_out(1) := sub_1 xor CELER_ASCON_rotate_right(sub_1, 61) xor CELER_ASCON_rotate_right(sub_1, 39);
        state_out(2) := sub_2 xor CELER_ASCON_rotate_right(sub_2, 1)  xor CELER_ASCON_rotate_right(sub_2, 6);
        state_out(3) := sub_3 xor CELER_ASCON_rotate_right(sub_3, 10) xor CELER_ASCON_rotate_right(sub_3, 17);
        state_out(4) := sub_4 xor CELER_ASCON_rotate_right(sub_4, 7)  xor CELER_ASCON_rotate_right(sub_4, 41);

        return state_out;
    end function CELER_ASCON_round;

    function CELER_ASCON_rounds (
        state_in     : celer_ascon_state_type;
        start_round  : unsigned(3 downto 0);
        rounds_count : positive
    ) return celer_ascon_state_type is
        variable working_state : celer_ascon_state_type;
    begin
        working_state := state_in;
        -- Aligned start_round allows bitwise OR instead of an adder per unrolled step
        for step in 0 to rounds_count - 1 loop
            working_state := CELER_ASCON_round(
                working_state,
                CELER_ASCON_round_constant(start_round or to_unsigned(step, 4))
            );
        end loop;
        return working_state;
    end function CELER_ASCON_rounds;

    function CELER_ASCON_constant_time_equal_128 (
        computed_tag : std_logic_vector(127 downto 0);
        expected_tag : std_logic_vector(127 downto 0)
    ) return std_logic is
        constant CELER_ZERO_128 : std_logic_vector(127 downto 0) := (others => '0');
        variable diff_128       : std_logic_vector(127 downto 0);
    begin
        diff_128 := computed_tag xor expected_tag;
        if diff_128 = CELER_ZERO_128 then
            return '1';
        else
            return '0';
        end if;
    end function CELER_ASCON_constant_time_equal_128;

end package body celer_ascon_package;
