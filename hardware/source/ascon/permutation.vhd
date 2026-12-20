--! @file      permutation.vhd
--! @brief     Reusable synchronous Ascon-p[12] / Ascon-p[8] permutation engine.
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

--! @brief   Configurable-unroll synchronous 320-bit Ascon-p permutation unit.
--! @see     NIST SP 800-232 Section 3, ISO/IEC 19790:2012 Section 7.9.7, FAA AC 20-148
--! @warning ROUNDS_PER_CYCLE must be 1, 2, or 4 (divisors of both 8 and 12).
entity celer_ascon_permutation is
    generic (
        ROUNDS_PER_CYCLE : positive := 1
    );
    port (
        clock          : in  std_logic;
        reset_active_n : in  std_logic;
        zeroize        : in  std_logic;
        start          : in  std_logic;
        rounds_is_8    : in  std_logic; -- '0' = p[12] (0..11), '1' = p[8] (4..11)
        state_in       : in  celer_ascon_state_type;
        state_out      : out celer_ascon_state_type;
        busy           : out std_logic;
        done           : out std_logic
    );
end entity celer_ascon_permutation;

architecture rtl of celer_ascon_permutation is

    constant LAST_ROUND_INDEX : unsigned(3 downto 0) := to_unsigned(12 - ROUNDS_PER_CYCLE, 4);
    constant ROUND_STEP       : unsigned(3 downto 0) := to_unsigned(ROUNDS_PER_CYCLE, 4);

    signal state_reg          : celer_ascon_state_type := CELER_ASCON_STATE_ZERO;
    signal round_index_reg    : unsigned(3 downto 0)   := (others => '0');
    signal running_reg        : std_logic              := '0';
    signal done_reg           : std_logic              := '0';

    signal round_input_state  : celer_ascon_state_type;
    signal active_round_index : unsigned(3 downto 0);
    signal next_round_state   : celer_ascon_state_type;

begin

    assert (ROUNDS_PER_CYCLE = 1) or (ROUNDS_PER_CYCLE = 2) or (ROUNDS_PER_CYCLE = 4)
        report "celer_ascon_permutation: ROUNDS_PER_CYCLE must be 1, 2, or 4"
        severity failure;

    state_out <= state_reg;
    busy      <= running_reg;
    done      <= done_reg;

    -- Mux round inputs before a single shared unrolled Ascon-p datapath
    process_round_select : process(running_reg, rounds_is_8, state_in, state_reg, round_index_reg)
    begin
        if running_reg = '0' then
            round_input_state <= state_in;
            if rounds_is_8 = '1' then
                active_round_index <= to_unsigned(4, 4);
            else
                active_round_index <= to_unsigned(0, 4);
            end if;
        else
            round_input_state  <= state_reg;
            active_round_index <= round_index_reg;
        end if;
    end process process_round_select;

    next_round_state <= CELER_ASCON_rounds(round_input_state, active_round_index, ROUNDS_PER_CYCLE);

    process_permutation : process(clock)
    begin
        if rising_edge(clock) then
            -- Zeroize state on reset or explicit zeroize (ISO/IEC 19790:2012 Section 7.9.7)
            if (reset_active_n = '0') or (zeroize = '1') then
                state_reg       <= CELER_ASCON_STATE_ZERO;
                round_index_reg <= (others => '0');
                running_reg     <= '0';
                done_reg        <= '0';
            else
                done_reg <= '0';

                if (running_reg = '1') or (start = '1') then
                    state_reg <= next_round_state;
                    if active_round_index = LAST_ROUND_INDEX then
                        round_index_reg <= (others => '0');
                        running_reg     <= '0';
                        done_reg        <= '1';
                    else
                        round_index_reg <= active_round_index + ROUND_STEP;
                        running_reg     <= '1';
                    end if;
                end if;
            end if;
        end if;
    end process process_permutation;

end architecture rtl;
