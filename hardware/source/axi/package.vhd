--! @file      package.vhd
--! @brief     AMBA AXI4-Lite constants, peripheral register maps, and WSTRB helper.
--! @see       ARM IHI 0022E (AMBA AXI and ACE Protocol Specification)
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

--! @brief AXI4-Lite protocol and PL peripheral MMIO definitions (strict VHDL-1993 subset).
--! @see   ARM IHI 0022E Sections A3.4.3, A3.4.4, and B1.1
package celer_axi_package is

    constant CELER_AXI_DATA_WIDTH            : positive := 32;
    constant CELER_AXI_STRB_WIDTH            : positive := 4;
    constant CELER_AXI_RESP_OKAY             : std_logic_vector(1 downto 0) := "00";
    constant CELER_AXI_RESP_EXOKAY           : std_logic_vector(1 downto 0) := "01";
    constant CELER_AXI_RESP_SLVERR           : std_logic_vector(1 downto 0) := "10";
    constant CELER_AXI_RESP_DECERR           : std_logic_vector(1 downto 0) := "11";

    -- AXI4-Lite probe register map (must match software/source/hal/pl/probe.c)
    constant CELER_AXI_PROBE_ADDR_WIDTH      : positive := 5;
    constant CELER_AXI_PROBE_MAGIC_ID        : std_logic_vector(31 downto 0) := x"43454C52"; -- "CELR"
    constant CELER_AXI_PROBE_VERSION         : std_logic_vector(31 downto 0) := x"00010000"; -- v1.0.0

    constant CELER_AXI_PROBE_IDX_ID          : std_logic_vector(2 downto 0) := "000"; -- 0x00
    constant CELER_AXI_PROBE_IDX_VERSION     : std_logic_vector(2 downto 0) := "001"; -- 0x04
    constant CELER_AXI_PROBE_IDX_SCRATCH     : std_logic_vector(2 downto 0) := "010"; -- 0x08
    constant CELER_AXI_PROBE_IDX_CYCLE_LO    : std_logic_vector(2 downto 0) := "011"; -- 0x0C
    constant CELER_AXI_PROBE_IDX_CYCLE_HI    : std_logic_vector(2 downto 0) := "100"; -- 0x10
    constant CELER_AXI_PROBE_IDX_OP_A        : std_logic_vector(2 downto 0) := "101"; -- 0x14
    constant CELER_AXI_PROBE_IDX_OP_B        : std_logic_vector(2 downto 0) := "110"; -- 0x18
    constant CELER_AXI_PROBE_IDX_RES_XOR     : std_logic_vector(2 downto 0) := "111"; -- 0x1C

    constant CELER_AXI_PROBE_OFF_ID          : std_logic_vector(4 downto 0) := "00000"; -- 0x00
    constant CELER_AXI_PROBE_OFF_VERSION     : std_logic_vector(4 downto 0) := "00100"; -- 0x04
    constant CELER_AXI_PROBE_OFF_SCRATCH     : std_logic_vector(4 downto 0) := "01000"; -- 0x08
    constant CELER_AXI_PROBE_OFF_CYCLE_LO    : std_logic_vector(4 downto 0) := "01100"; -- 0x0C
    constant CELER_AXI_PROBE_OFF_CYCLE_HI    : std_logic_vector(4 downto 0) := "10000"; -- 0x10
    constant CELER_AXI_PROBE_OFF_OP_A        : std_logic_vector(4 downto 0) := "10100"; -- 0x14
    constant CELER_AXI_PROBE_OFF_OP_B        : std_logic_vector(4 downto 0) := "11000"; -- 0x18
    constant CELER_AXI_PROBE_OFF_RES_XOR     : std_logic_vector(4 downto 0) := "11100"; -- 0x1C

    -- AXI4-Lite Ascon register map (must match software/source/hal/pl/ascon.c)
    constant CELER_AXI_ASCON_ADDR_WIDTH      : positive := 7;
    constant CELER_AXI_ASCON_MAGIC_ID        : std_logic_vector(31 downto 0) := x"4153434E"; -- "ASCN"
    constant CELER_AXI_ASCON_VERSION         : std_logic_vector(31 downto 0) := x"00010000"; -- v1.0.0

    constant CELER_AXI_ASCON_IDX_ID          : std_logic_vector(4 downto 0) := "00000"; -- 0x00
    constant CELER_AXI_ASCON_IDX_VERSION     : std_logic_vector(4 downto 0) := "00001"; -- 0x04
    constant CELER_AXI_ASCON_IDX_STATUS      : std_logic_vector(4 downto 0) := "00010"; -- 0x08
    constant CELER_AXI_ASCON_IDX_CONTROL     : std_logic_vector(4 downto 0) := "00011"; -- 0x0C
    constant CELER_AXI_ASCON_IDX_KEY_0       : std_logic_vector(4 downto 0) := "00100"; -- 0x10
    constant CELER_AXI_ASCON_IDX_KEY_1       : std_logic_vector(4 downto 0) := "00101"; -- 0x14
    constant CELER_AXI_ASCON_IDX_KEY_2       : std_logic_vector(4 downto 0) := "00110"; -- 0x18
    constant CELER_AXI_ASCON_IDX_KEY_3       : std_logic_vector(4 downto 0) := "00111"; -- 0x1C
    constant CELER_AXI_ASCON_IDX_NONCE_0     : std_logic_vector(4 downto 0) := "01000"; -- 0x20
    constant CELER_AXI_ASCON_IDX_NONCE_1     : std_logic_vector(4 downto 0) := "01001"; -- 0x24
    constant CELER_AXI_ASCON_IDX_NONCE_2     : std_logic_vector(4 downto 0) := "01010"; -- 0x28
    constant CELER_AXI_ASCON_IDX_NONCE_3     : std_logic_vector(4 downto 0) := "01011"; -- 0x2C
    constant CELER_AXI_ASCON_IDX_EXPTAG_0    : std_logic_vector(4 downto 0) := "01100"; -- 0x30
    constant CELER_AXI_ASCON_IDX_EXPTAG_1    : std_logic_vector(4 downto 0) := "01101"; -- 0x34
    constant CELER_AXI_ASCON_IDX_EXPTAG_2    : std_logic_vector(4 downto 0) := "01110"; -- 0x38
    constant CELER_AXI_ASCON_IDX_EXPTAG_3    : std_logic_vector(4 downto 0) := "01111"; -- 0x3C
    constant CELER_AXI_ASCON_IDX_DATA_IN_0   : std_logic_vector(4 downto 0) := "10000"; -- 0x40
    constant CELER_AXI_ASCON_IDX_DATA_IN_1   : std_logic_vector(4 downto 0) := "10001"; -- 0x44
    constant CELER_AXI_ASCON_IDX_DATA_IN_2   : std_logic_vector(4 downto 0) := "10010"; -- 0x48
    constant CELER_AXI_ASCON_IDX_DATA_IN_3   : std_logic_vector(4 downto 0) := "10011"; -- 0x4C
    constant CELER_AXI_ASCON_IDX_IN_CTRL     : std_logic_vector(4 downto 0) := "10100"; -- 0x50
    constant CELER_AXI_ASCON_IDX_OUT_CTRL    : std_logic_vector(4 downto 0) := "10101"; -- 0x54
    constant CELER_AXI_ASCON_IDX_DATA_OUT_0  : std_logic_vector(4 downto 0) := "11000"; -- 0x60
    constant CELER_AXI_ASCON_IDX_DATA_OUT_1  : std_logic_vector(4 downto 0) := "11001"; -- 0x64
    constant CELER_AXI_ASCON_IDX_DATA_OUT_2  : std_logic_vector(4 downto 0) := "11010"; -- 0x68
    constant CELER_AXI_ASCON_IDX_DATA_OUT_3  : std_logic_vector(4 downto 0) := "11011"; -- 0x6C
    constant CELER_AXI_ASCON_IDX_TAG_0       : std_logic_vector(4 downto 0) := "11100"; -- 0x70
    constant CELER_AXI_ASCON_IDX_TAG_1       : std_logic_vector(4 downto 0) := "11101"; -- 0x74
    constant CELER_AXI_ASCON_IDX_TAG_2       : std_logic_vector(4 downto 0) := "11110"; -- 0x78
    constant CELER_AXI_ASCON_IDX_TAG_3       : std_logic_vector(4 downto 0) := "11111"; -- 0x7C

    constant CELER_AXI_ASCON_OFF_ID          : std_logic_vector(6 downto 0) := "0000000"; -- 0x00
    constant CELER_AXI_ASCON_OFF_VERSION     : std_logic_vector(6 downto 0) := "0000100"; -- 0x04
    constant CELER_AXI_ASCON_OFF_STATUS      : std_logic_vector(6 downto 0) := "0001000"; -- 0x08
    constant CELER_AXI_ASCON_OFF_CONTROL     : std_logic_vector(6 downto 0) := "0001100"; -- 0x0C
    constant CELER_AXI_ASCON_OFF_KEY_0       : std_logic_vector(6 downto 0) := "0010000"; -- 0x10
    constant CELER_AXI_ASCON_OFF_KEY_1       : std_logic_vector(6 downto 0) := "0010100"; -- 0x14
    constant CELER_AXI_ASCON_OFF_KEY_2       : std_logic_vector(6 downto 0) := "0011000"; -- 0x18
    constant CELER_AXI_ASCON_OFF_KEY_3       : std_logic_vector(6 downto 0) := "0011100"; -- 0x1C
    constant CELER_AXI_ASCON_OFF_NONCE_0     : std_logic_vector(6 downto 0) := "0100000"; -- 0x20
    constant CELER_AXI_ASCON_OFF_NONCE_1     : std_logic_vector(6 downto 0) := "0100100"; -- 0x24
    constant CELER_AXI_ASCON_OFF_NONCE_2     : std_logic_vector(6 downto 0) := "0101000"; -- 0x28
    constant CELER_AXI_ASCON_OFF_NONCE_3     : std_logic_vector(6 downto 0) := "0101100"; -- 0x2C
    constant CELER_AXI_ASCON_OFF_EXPTAG_0    : std_logic_vector(6 downto 0) := "0110000"; -- 0x30
    constant CELER_AXI_ASCON_OFF_EXPTAG_1    : std_logic_vector(6 downto 0) := "0110100"; -- 0x34
    constant CELER_AXI_ASCON_OFF_EXPTAG_2    : std_logic_vector(6 downto 0) := "0111000"; -- 0x38
    constant CELER_AXI_ASCON_OFF_EXPTAG_3    : std_logic_vector(6 downto 0) := "0111100"; -- 0x3C
    constant CELER_AXI_ASCON_OFF_DATA_IN_0   : std_logic_vector(6 downto 0) := "1000000"; -- 0x40
    constant CELER_AXI_ASCON_OFF_DATA_IN_1   : std_logic_vector(6 downto 0) := "1000100"; -- 0x44
    constant CELER_AXI_ASCON_OFF_DATA_IN_2   : std_logic_vector(6 downto 0) := "1001000"; -- 0x48
    constant CELER_AXI_ASCON_OFF_DATA_IN_3   : std_logic_vector(6 downto 0) := "1001100"; -- 0x4C
    constant CELER_AXI_ASCON_OFF_IN_CTRL     : std_logic_vector(6 downto 0) := "1010000"; -- 0x50
    constant CELER_AXI_ASCON_OFF_OUT_CTRL    : std_logic_vector(6 downto 0) := "1010100"; -- 0x54
    constant CELER_AXI_ASCON_OFF_DATA_OUT_0  : std_logic_vector(6 downto 0) := "1100000"; -- 0x60
    constant CELER_AXI_ASCON_OFF_DATA_OUT_1  : std_logic_vector(6 downto 0) := "1100100"; -- 0x64
    constant CELER_AXI_ASCON_OFF_DATA_OUT_2  : std_logic_vector(6 downto 0) := "1101000"; -- 0x68
    constant CELER_AXI_ASCON_OFF_DATA_OUT_3  : std_logic_vector(6 downto 0) := "1101100"; -- 0x6C
    constant CELER_AXI_ASCON_OFF_TAG_0       : std_logic_vector(6 downto 0) := "1110000"; -- 0x70
    constant CELER_AXI_ASCON_OFF_TAG_1       : std_logic_vector(6 downto 0) := "1110100"; -- 0x74
    constant CELER_AXI_ASCON_OFF_TAG_2       : std_logic_vector(6 downto 0) := "1111000"; -- 0x78
    constant CELER_AXI_ASCON_OFF_TAG_3       : std_logic_vector(6 downto 0) := "1111100"; -- 0x7C

    --! @brief     Apply 4-bit WSTRB byte-lane mask to a 32-bit register word.
    --! @see       ARM IHI 0022E Section A3.4.3
    --! @param[in] current_value  Existing 32-bit register value.
    --! @param[in] write_value    Incoming 32-bit write data.
    --! @param[in] write_strobe   4-bit byte-enable strobe.
    --! @return    32-bit masked result.
    function CELER_AXI_apply_wstrb (
        current_value : std_logic_vector(31 downto 0);
        write_value   : std_logic_vector(31 downto 0);
        write_strobe  : std_logic_vector(3 downto 0)
    ) return std_logic_vector;

end package celer_axi_package;

package body celer_axi_package is

    function CELER_AXI_apply_wstrb (
        current_value : std_logic_vector(31 downto 0);
        write_value   : std_logic_vector(31 downto 0);
        write_strobe  : std_logic_vector(3 downto 0)
    ) return std_logic_vector is
        variable masked_result : std_logic_vector(31 downto 0);
    begin
        masked_result := current_value;
        for byte_index in 0 to 3 loop
            if write_strobe(byte_index) = '1' then
                masked_result((8 * byte_index) + 7 downto 8 * byte_index) :=
                    write_value((8 * byte_index) + 7 downto 8 * byte_index);
            end if;
        end loop;
        return masked_result;
    end function CELER_AXI_apply_wstrb;

end package body celer_axi_package;
