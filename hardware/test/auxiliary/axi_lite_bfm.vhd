--! @file      axi_lite_bfm.vhd
--! @brief     AMBA AXI4-Lite Manager Bus Functional Model (BFM) for VHDL testbenches.
--! @see       ARM IHI 0022E Sections A3.2.1, A3.3.1, and A3.4.3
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

use work.celer_axi_package.all;

--! @brief AXI4-Lite Manager BFM supporting skewed AW/W arrival and BREADY/RREADY backpressure.
package celer_tb_axi_lite_bfm is

    --! @brief     Execute an AXI4-Lite write with optional channel skew and BREADY backpressure.
    --! @see       ARM IHI 0022E Sections A3.2.1, A3.3.1, and A3.4.3
    --! @param      clock,awaddr,awvalid,awready,wdata,wstrb,wvalid,wready,bresp,bvalid,bready AXI4-Lite write channel signals.
    --! @param[in]  address         Target byte address.
    --! @param[in]  data            32-bit write payload.
    --! @param[in]  strobe          4-bit byte-lane write strobe.
    --! @param[in]  aw_delay        Cycles to delay AWVALID (tests W-before-AW).
    --! @param[in]  w_delay         Cycles to delay WVALID (tests AW-before-W).
    --! @param[in]  bready_delay    Cycles to withhold BREADY after BVALID rises.
    procedure CELER_TB_axi_lite_write (
        signal   clock        : in  std_logic;
        signal   awaddr       : out std_logic_vector;
        signal   awvalid      : out std_logic;
        signal   awready      : in  std_logic;
        signal   wdata        : out std_logic_vector(31 downto 0);
        signal   wstrb        : out std_logic_vector(3 downto 0);
        signal   wvalid       : out std_logic;
        signal   wready       : in  std_logic;
        signal   bresp        : in  std_logic_vector(1 downto 0);
        signal   bvalid       : in  std_logic;
        signal   bready       : out std_logic;
        constant address      : in  std_logic_vector;
        constant data         : in  std_logic_vector(31 downto 0);
        constant strobe       : in  std_logic_vector(3 downto 0) := "1111";
        constant aw_delay     : in  natural := 0;
        constant w_delay      : in  natural := 0;
        constant bready_delay : in  natural := 0
    );

    --! @brief     Execute an AXI4-Lite read with optional RREADY backpressure.
    --! @see       ARM IHI 0022E Sections A3.2.1 and A3.3.1
    --! @param      clock,araddr,arvalid,arready,rdata,rresp,rvalid,rready AXI4-Lite read channel signals.
    --! @param[in]  address         Target byte address.
    --! @param[out] data            32-bit read data returned by subordinate.
    --! @param[in]  rready_delay    Cycles to withhold RREADY after RVALID rises.
    procedure CELER_TB_axi_lite_read (
        signal   clock        : in  std_logic;
        signal   araddr       : out std_logic_vector;
        signal   arvalid      : out std_logic;
        signal   arready      : in  std_logic;
        signal   rdata        : in  std_logic_vector(31 downto 0);
        signal   rresp        : in  std_logic_vector(1 downto 0);
        signal   rvalid       : in  std_logic;
        signal   rready       : out std_logic;
        constant address      : in  std_logic_vector;
        variable data         : out std_logic_vector(31 downto 0);
        constant rready_delay : in  natural := 0
    );

end package celer_tb_axi_lite_bfm;

package body celer_tb_axi_lite_bfm is

    procedure CELER_TB_axi_lite_write (
        signal   clock        : in  std_logic;
        signal   awaddr       : out std_logic_vector;
        signal   awvalid      : out std_logic;
        signal   awready      : in  std_logic;
        signal   wdata        : out std_logic_vector(31 downto 0);
        signal   wstrb        : out std_logic_vector(3 downto 0);
        signal   wvalid       : out std_logic;
        signal   wready       : in  std_logic;
        signal   bresp        : in  std_logic_vector(1 downto 0);
        signal   bvalid       : in  std_logic;
        signal   bready       : out std_logic;
        constant address      : in  std_logic_vector;
        constant data         : in  std_logic_vector(31 downto 0);
        constant strobe       : in  std_logic_vector(3 downto 0) := "1111";
        constant aw_delay     : in  natural := 0;
        constant w_delay      : in  natural := 0;
        constant bready_delay : in  natural := 0
    ) is
        variable write_address_done : boolean := false;
        variable write_data_done    : boolean := false;
        variable write_address_sent : boolean := false;
        variable write_data_sent    : boolean := false;
        variable cycle_count        : natural := 0;
    begin
        wait until rising_edge(clock);

        if aw_delay = 0 then
            awaddr             <= address;
            awvalid            <= '1';
            write_address_sent := true;
        else
            awvalid            <= '0';
        end if;

        if w_delay = 0 then
            wdata           <= data;
            wstrb           <= strobe;
            wvalid          <= '1';
            write_data_sent := true;
        else
            wvalid          <= '0';
        end if;

        if bready_delay = 0 then
            bready <= '1';
        else
            bready <= '0';
        end if;

        while not (write_address_done and write_data_done) loop
            wait until rising_edge(clock);
            cycle_count := cycle_count + 1;

            if write_address_sent and awready = '1' then
                awvalid            <= '0';
                write_address_done := true;
            elsif (not write_address_sent) and (cycle_count >= aw_delay) then
                awaddr             <= address;
                awvalid            <= '1';
                write_address_sent := true;
            end if;

            if write_data_sent and wready = '1' then
                wvalid          <= '0';
                write_data_done := true;
            elsif (not write_data_sent) and (cycle_count >= w_delay) then
                wdata           <= data;
                wstrb           <= strobe;
                wvalid          <= '1';
                write_data_sent := true;
            end if;
        end loop;

        loop
            wait until rising_edge(clock);
            exit when bvalid = '1';
        end loop;

        if bready_delay > 0 then
            for wait_cycle in 1 to bready_delay loop
                assert bvalid = '1'
                    report "BFM: BVALID dropped before BREADY"
                    severity failure;
                wait until rising_edge(clock);
            end loop;
            bready <= '1';
            wait until rising_edge(clock);
        end if;

        assert bresp = CELER_AXI_RESP_OKAY
            report "BFM: AXI write BRESP != OKAY"
            severity failure;
        bready <= '0';
    end procedure CELER_TB_axi_lite_write;

    procedure CELER_TB_axi_lite_read (
        signal   clock        : in  std_logic;
        signal   araddr       : out std_logic_vector;
        signal   arvalid      : out std_logic;
        signal   arready      : in  std_logic;
        signal   rdata        : in  std_logic_vector(31 downto 0);
        signal   rresp        : in  std_logic_vector(1 downto 0);
        signal   rvalid       : in  std_logic;
        signal   rready       : out std_logic;
        constant address      : in  std_logic_vector;
        variable data         : out std_logic_vector(31 downto 0);
        constant rready_delay : in  natural := 0
    ) is
    begin
        wait until rising_edge(clock);
        araddr  <= address;
        arvalid <= '1';
        if rready_delay = 0 then
            rready <= '1';
        else
            rready <= '0';
        end if;

        loop
            wait until rising_edge(clock);
            exit when arready = '1';
        end loop;

        -- ARM IHI 0022E A3.3.1 Fig. A3-4: RVALID must not precede AR handshake
        assert rvalid = '0'
            report "BFM: RVALID asserted before AR handshake completed"
            severity failure;

        arvalid <= '0';

        loop
            wait until rising_edge(clock);
            exit when rvalid = '1';
        end loop;

        if rready_delay > 0 then
            for wait_cycle in 1 to rready_delay loop
                assert rvalid = '1'
                    report "BFM: RVALID dropped before RREADY"
                    severity failure;
                wait until rising_edge(clock);
            end loop;
            rready <= '1';
            wait until rising_edge(clock);
        end if;

        assert rresp = CELER_AXI_RESP_OKAY
            report "BFM: AXI read RRESP != OKAY"
            severity failure;
        data   := rdata;
        rready <= '0';
    end procedure CELER_TB_axi_lite_read;

end package body celer_tb_axi_lite_bfm;
