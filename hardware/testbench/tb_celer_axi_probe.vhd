--! @file      tb_celer_axi_probe.vhd
--! @brief     Self-checking GHDL testbench for celer_axi_probe (T1..T8 + AXI4-Lite monitor).
--! @see       ARM IHI 0022E, RTCA DO-254 Section 6.2
--! @Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
--! @author    Manoel Serafim
--! SPDX-License-Identifier: AGPL-3.0-or-later

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.celer_axi_pkg.all;
use work.tb_axi_lite_bfm_pkg.all;

--! @brief Unit-level verification testbench for celer_axi_probe.
--! @see   ARM IHI 0022E, RTCA DO-254 Section 6.2
entity tb_celer_axi_probe is
end entity tb_celer_axi_probe;

architecture simulation of tb_celer_axi_probe is

    constant CLOCK_PERIOD : time := 10 ns; -- 100 MHz FCLK_CLK0 (AMD-UG585-CH25)

    signal clock           : std_logic := '0';
    signal reset_active_n  : std_logic := '0';
    signal simulation_done : boolean   := false;

    signal awaddr  : std_logic_vector(4 downto 0)  := (others => '0');
    signal awprot  : std_logic_vector(2 downto 0)  := (others => '0');
    signal awvalid : std_logic := '0';
    signal awready : std_logic;

    signal wdata   : std_logic_vector(31 downto 0) := (others => '0');
    signal wstrb   : std_logic_vector(3 downto 0)  := (others => '1');
    signal wvalid  : std_logic := '0';
    signal wready  : std_logic;

    signal bresp   : std_logic_vector(1 downto 0);
    signal bvalid  : std_logic;
    signal bready  : std_logic := '0';

    signal araddr  : std_logic_vector(4 downto 0)  := (others => '0');
    signal arprot  : std_logic_vector(2 downto 0)  := (others => '0');
    signal arvalid : std_logic := '0';
    signal arready : std_logic;

    signal rdata   : std_logic_vector(31 downto 0);
    signal rresp   : std_logic_vector(1 downto 0);
    signal rvalid  : std_logic;
    signal rready  : std_logic := '0';

begin

    clock <= not clock after CLOCK_PERIOD / 2 when not simulation_done else '0';

    device_under_test : entity work.celer_axi_probe
        generic map (
            C_S_AXI_ADDR_WIDTH => C_PROBE_ADDR_WIDTH,
            C_S_AXI_DATA_WIDTH => C_AXI_DATA_WIDTH
        )
        port map (
            s_axi_aclk    => clock,
            s_axi_aresetn => reset_active_n,
            s_axi_awaddr  => awaddr,
            s_axi_awprot  => awprot,
            s_axi_awvalid => awvalid,
            s_axi_awready => awready,
            s_axi_wdata   => wdata,
            s_axi_wstrb   => wstrb,
            s_axi_wvalid  => wvalid,
            s_axi_wready  => wready,
            s_axi_bresp   => bresp,
            s_axi_bvalid  => bvalid,
            s_axi_bready  => bready,
            s_axi_araddr  => araddr,
            s_axi_arprot  => arprot,
            s_axi_arvalid => arvalid,
            s_axi_arready => arready,
            s_axi_rdata   => rdata,
            s_axi_rresp   => rresp,
            s_axi_rvalid  => rvalid,
            s_axi_rready  => rready
        );

    -- Continuous AXI4-Lite protocol monitor (ARM IHI 0022E Sections A3.1.2, A3.2.1, A3.3.1)
    process_axi_checker : process(clock)
        variable previous_in_reset : boolean := false;
        variable b_channel_held    : boolean := false;
        variable previous_bresp    : std_logic_vector(1 downto 0) := "00";
        variable r_channel_held    : boolean := false;
        variable previous_rdata    : std_logic_vector(31 downto 0) := (others => '0');
        variable previous_rresp    : std_logic_vector(1 downto 0) := "00";
        variable ar_pending        : boolean := false;
        variable aw_pending        : boolean := false;
        variable w_pending         : boolean := false;
    begin
        if rising_edge(clock) then
            if reset_active_n = '0' then
                if previous_in_reset then
                    assert bvalid = '0'
                        report "AXI CHECKER: BVALID must be LOW during reset (A3.1.2)"
                        severity failure;
                    assert rvalid = '0'
                        report "AXI CHECKER: RVALID must be LOW during reset (A3.1.2)"
                        severity failure;
                end if;
                previous_in_reset := true;
                b_channel_held    := false;
                r_channel_held    := false;
                ar_pending        := false;
                aw_pending        := false;
                w_pending         := false;
            else
                previous_in_reset := false;

                if b_channel_held then
                    assert bvalid = '1'
                        report "AXI CHECKER: BVALID deasserted before BREADY (A3.2.1)"
                        severity failure;
                    assert bresp = previous_bresp
                        report "AXI CHECKER: BRESP changed while waiting for BREADY"
                        severity failure;
                end if;

                if r_channel_held then
                    assert rvalid = '1'
                        report "AXI CHECKER: RVALID deasserted before RREADY (A3.2.1)"
                        severity failure;
                    assert rdata = previous_rdata and rresp = previous_rresp
                        report "AXI CHECKER: RDATA/RRESP changed while waiting for RREADY"
                        severity failure;
                end if;

                if bvalid = '1' and (not b_channel_held) then
                    assert aw_pending and w_pending
                        report "AXI CHECKER: BVALID asserted without prior AW & W handshakes (A3.3.1)"
                        severity failure;
                end if;

                if rvalid = '1' and (not r_channel_held) then
                    assert ar_pending
                        report "AXI CHECKER: RVALID asserted without prior AR handshake (A3.3.1)"
                        severity failure;
                end if;

                if awvalid = '1' and awready = '1' then
                    aw_pending := true;
                end if;
                if wvalid = '1' and wready = '1' then
                    w_pending := true;
                end if;
                if arvalid = '1' and arready = '1' then
                    ar_pending := true;
                end if;

                if bvalid = '1' and bready = '1' then
                    b_channel_held := false;
                    aw_pending     := false;
                    w_pending      := false;
                elsif bvalid = '1' and bready = '0' then
                    b_channel_held := true;
                    previous_bresp := bresp;
                end if;

                if rvalid = '1' and rready = '1' then
                    r_channel_held := false;
                    ar_pending     := false;
                elsif rvalid = '1' and rready = '0' then
                    r_channel_held := true;
                    previous_rdata := rdata;
                    previous_rresp := rresp;
                end if;
            end if;
        end if;
    end process process_axi_checker;

    process_stimulus : process
        variable read_data   : std_logic_vector(31 downto 0);
        variable read_high   : std_logic_vector(31 downto 0);
        variable cycle_start : unsigned(31 downto 0);
        variable cycle_end   : unsigned(31 downto 0);
    begin
        -- T1: Active-low reset & post-reset zero state (ARM-IHI0022E-A3.1.2)
        reset_active_n <= '0';
        for wait_cycle in 0 to 4 loop
            wait until rising_edge(clock);
        end loop;
        assert awready = '0' and wready = '0' and bvalid = '0'
            report "T1 FAIL: Write outputs not reset to 0" severity failure;
        assert arready = '0' and rvalid = '0'
            report "T1 FAIL: Read outputs not reset to 0" severity failure;
        reset_active_n <= '1';

        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"00000000" report "T1 FAIL: SCRATCH not 0 after reset" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_OP_A, read_data);
        assert read_data = x"00000000" report "T1 FAIL: OP_A not 0 after reset" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_OP_B, read_data);
        assert read_data = x"00000000" report "T1 FAIL: OP_B not 0 after reset" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_RES_XOR, read_data);
        assert read_data = x"00000000" report "T1 FAIL: RES_XOR not 0 after reset" severity failure;

        -- T2: Identity and version constants
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_ID, read_data);
        assert read_data = C_PROBE_MAGIC_ID report "T2 FAIL: REG_ID mismatch" severity failure;

        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_VERSION, read_data);
        assert read_data = C_PROBE_VERSION report "T2 FAIL: REG_VERSION mismatch" severity failure;

        -- T3: Full and partial WSTRB masking (ARM IHI 0022E A3.4.3)
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"DEADBEEF", "1111");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"DEADBEEF" report "T3 FAIL: SCRATCH full write mismatch" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"FFFFFFFF", "0000");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"DEADBEEF" report "T3 FAIL: SCRATCH WSTRB=0000 corrupted register" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"12345678", "0101");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"DE34BE78" report "T3 FAIL: SCRATCH WSTRB=0101 mismatch" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"AABBCCDD", "1010");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"AA34CC78" report "T3 FAIL: SCRATCH WSTRB=1010 mismatch" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_A, x"11223344", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_A, x"990000FF", "1001");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_OP_A, read_data);
        assert read_data = x"992233FF" report "T3 FAIL: OP_A WSTRB=1001 mismatch" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_B, x"55667788", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_B, x"00AA5500", "0110");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_OP_B, read_data);
        assert read_data = x"55AA5588" report "T3 FAIL: OP_B WSTRB=0110 mismatch" severity failure;

        -- T4: 32-bit XOR datapath
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_A, x"A5A55A5A", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_OP_B, x"0F0FF0F0", "1111");
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_RES_XOR, read_data);
        assert read_data = x"AAAAAAAA" report "T4 FAIL: RES_XOR mismatch" severity failure;

        -- T5: Read-only register write protection (write-ignored policy)
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_ID, x"00000000", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_VERSION, x"FFFFFFFF", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_CYCLE_LO, x"CAFEBABE", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_CYCLE_HI, x"CAFEBABE", "1111");
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_RES_XOR, x"12345678", "1111");

        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_ID, read_data);
        assert read_data = C_PROBE_MAGIC_ID report "T5 FAIL: RO REG_ID modified" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_VERSION, read_data);
        assert read_data = C_PROBE_VERSION report "T5 FAIL: RO REG_VERSION modified" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_RES_XOR, read_data);
        assert read_data = x"AAAAAAAA" report "T5 FAIL: RO REG_RES_XOR modified" severity failure;

        -- T6: Atomic 64-bit cycle counter and monotonicity
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_CYCLE_LO, read_data);
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_CYCLE_HI, read_high);
        cycle_start := unsigned(read_data);
        assert read_high = x"00000000" report "T6 FAIL: CYCLE_HI unexpected non-zero value" severity failure;

        for wait_cycle in 0 to 19 loop
            wait until rising_edge(clock);
        end loop;

        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_CYCLE_LO, read_data);
        cycle_end := unsigned(read_data);
        assert cycle_end > cycle_start + 20 report "T6 FAIL: CYCLE_LO did not advance monotonically" severity failure;

        -- T7: Skewed AW/W arrival & BREADY/RREADY backpressure (ARM-IHI0022E-A3.3.1)
        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"13579BDF", "1111", aw_delay => 0, w_delay => 3, bready_delay => 4);
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready,
                      C_PROBE_OFF_SCRATCH, read_data, rready_delay => 4);
        assert read_data = x"13579BDF" report "T7 FAIL: AW-before-W or RREADY backpressure mismatch" severity failure;

        axi_lite_write(clock, awaddr, awvalid, awready, wdata, wstrb, wvalid, wready, bresp, bvalid, bready,
                       C_PROBE_OFF_SCRATCH, x"2468ACE0", "1111", aw_delay => 3, w_delay => 0, bready_delay => 3);
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready,
                      C_PROBE_OFF_SCRATCH, read_data, rready_delay => 3);
        assert read_data = x"2468ACE0" report "T7 FAIL: W-before-AW mismatch" severity failure;

        -- T8: Mid-operation synchronous reset recovery (ARM-IHI0022E-A3.1.2)
        reset_active_n <= '0';
        for wait_cycle in 0 to 2 loop
            wait until rising_edge(clock);
        end loop;
        reset_active_n <= '1';

        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_SCRATCH, read_data);
        assert read_data = x"00000000" report "T8 FAIL: SCRATCH not cleared on mid-operation reset" severity failure;
        axi_lite_read(clock, araddr, arvalid, arready, rdata, rresp, rvalid, rready, C_PROBE_OFF_CYCLE_LO, read_data);
        assert unsigned(read_data) < cycle_end report "T8 FAIL: CYCLE_LO did not reset" severity failure;

        report "PASS: tb_celer_axi_probe (T1..T8 + continuous AXI4-Lite protocol checker passed)" severity note;
        simulation_done <= true;
        wait;
    end process process_stimulus;

end architecture simulation;
