--! @file      kat.vhd
--! @brief     Shared Known-Answer Test (KAT) hex/byte-packing utilities for VHDL testbenches.
--! @see       NIST SP 800-232, RTCA DO-254 Section 6.2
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

--! @brief Fixed-capacity KAT byte buffer utilities compatible with GHDL and Vivado xsim.
package celer_tb_kat is

    constant CELER_TB_MAX_KAT_BYTES : positive := 128;

    type celer_tb_byte_array_type is array (natural range <>) of std_logic_vector(7 downto 0);
    subtype celer_tb_byte_buffer_type is celer_tb_byte_array_type(0 to CELER_TB_MAX_KAT_BYTES - 1);

    constant CELER_TB_BYTE_BUFFER_ZERO : celer_tb_byte_buffer_type := (others => (others => '0'));

    function CELER_TB_hex_nibble (
        character_in : character
    ) return std_logic_vector;

    function CELER_TB_hex_to_buffer (
        hex_text : string
    ) return celer_tb_byte_buffer_type;

    function CELER_TB_bytes_to_le128 (
        data   : celer_tb_byte_buffer_type;
        offset : natural;
        count  : natural
    ) return std_logic_vector;

    function CELER_TB_hex_to_le128 (
        hex_text : string
    ) return std_logic_vector;

    function CELER_TB_pack_le32 (
        data        : celer_tb_byte_buffer_type;
        offset      : natural;
        total_bytes : natural
    ) return std_logic_vector;

end package celer_tb_kat;

package body celer_tb_kat is

    function CELER_TB_hex_nibble (
        character_in : character
    ) return std_logic_vector is
    begin
        case character_in is
            when '0'       => return "0000";
            when '1'       => return "0001";
            when '2'       => return "0010";
            when '3'       => return "0011";
            when '4'       => return "0100";
            when '5'       => return "0101";
            when '6'       => return "0110";
            when '7'       => return "0111";
            when '8'       => return "1000";
            when '9'       => return "1001";
            when 'A' | 'a' => return "1010";
            when 'B' | 'b' => return "1011";
            when 'C' | 'c' => return "1100";
            when 'D' | 'd' => return "1101";
            when 'E' | 'e' => return "1110";
            when 'F' | 'f' => return "1111";
            when others =>
                report "celer_tb_kat: invalid hex character" severity failure;
                return "0000";
        end case;
    end function CELER_TB_hex_nibble;

    function CELER_TB_hex_to_buffer (
        hex_text : string
    ) return celer_tb_byte_buffer_type is
        constant byte_count : natural := hex_text'length / 2;
        variable result     : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
    begin
        assert byte_count <= CELER_TB_MAX_KAT_BYTES
            report "CELER_TB_hex_to_buffer: input exceeds CELER_TB_MAX_KAT_BYTES"
            severity failure;
        if byte_count > 0 then
            for byte_index in 0 to byte_count - 1 loop
                result(byte_index) :=
                    CELER_TB_hex_nibble(hex_text(hex_text'low + (2 * byte_index))) &
                    CELER_TB_hex_nibble(hex_text(hex_text'low + (2 * byte_index) + 1));
            end loop;
        end if;
        return result;
    end function CELER_TB_hex_to_buffer;

    function CELER_TB_bytes_to_le128 (
        data   : celer_tb_byte_buffer_type;
        offset : natural;
        count  : natural
    ) return std_logic_vector is
        variable packed : std_logic_vector(127 downto 0) := (others => '0');
    begin
        for byte_index in 0 to 15 loop
            if byte_index < count then
                packed((8 * byte_index) + 7 downto 8 * byte_index) := data(offset + byte_index);
            end if;
        end loop;
        return packed;
    end function CELER_TB_bytes_to_le128;

    function CELER_TB_hex_to_le128 (
        hex_text : string
    ) return std_logic_vector is
        constant byte_count : natural                   := hex_text'length / 2;
        constant data       : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(hex_text);
    begin
        return CELER_TB_bytes_to_le128(data, 0, byte_count);
    end function CELER_TB_hex_to_le128;

    function CELER_TB_pack_le32 (
        data        : celer_tb_byte_buffer_type;
        offset      : natural;
        total_bytes : natural
    ) return std_logic_vector is
        variable word : std_logic_vector(31 downto 0) := (others => '0');
    begin
        for byte_index in 0 to 3 loop
            if (offset + byte_index) < total_bytes then
                word((8 * byte_index) + 7 downto 8 * byte_index) := data(offset + byte_index);
            end if;
        end loop;
        return word;
    end function CELER_TB_pack_le32;

end package body celer_tb_kat;
