--! @file      probe.vhd
--! @brief     AXI4-Lite platform bring-up probe peripheral for Zynq-7020 PL.
--! @see       ARM IHI 0022E (AMBA AXI4-Lite), AMD UG585 (Zynq-7000 TRM)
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

use work.celer_axi_package.all;

--! @brief   32-bit AXI4-Lite subordinate mapped at 0x43C0_0000 on Zynq M_AXI_GP0.
--! @see     ARM IHI 0022E Section B1.1, AMD UG585 Table 4-1, RTCA DO-254
--! @warning s_axi_awprot and s_axi_arprot are intentionally unused (all access
--!          levels permitted). Writes to read-only offsets are ignored with OKAY.
entity celer_axi_probe is
    generic (
        C_S_AXI_ADDR_WIDTH : integer := 5;
        C_S_AXI_DATA_WIDTH : integer := 32
    );
    port (
        s_axi_aclk    : in  std_logic;
        s_axi_aresetn : in  std_logic;

        s_axi_awaddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0);
        s_axi_awprot  : in  std_logic_vector(2 downto 0);
        s_axi_awvalid : in  std_logic;
        s_axi_awready : out std_logic;

        s_axi_wdata   : in  std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0);
        s_axi_wstrb   : in  std_logic_vector((C_S_AXI_DATA_WIDTH / 8) - 1 downto 0);
        s_axi_wvalid  : in  std_logic;
        s_axi_wready  : out std_logic;

        s_axi_bresp   : out std_logic_vector(1 downto 0);
        s_axi_bvalid  : out std_logic;
        s_axi_bready  : in  std_logic;

        s_axi_araddr  : in  std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0);
        s_axi_arprot  : in  std_logic_vector(2 downto 0);
        s_axi_arvalid : in  std_logic;
        s_axi_arready : out std_logic;

        s_axi_rdata   : out std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0);
        s_axi_rresp   : out std_logic_vector(1 downto 0);
        s_axi_rvalid  : out std_logic;
        s_axi_rready  : in  std_logic
    );

    -- Vivado IP Integrator interface binding (IEEE 1076-1993 entity scope, AMD UG994)
    attribute X_INTERFACE_INFO      : string;
    attribute X_INTERFACE_PARAMETER : string;

    attribute X_INTERFACE_INFO      of s_axi_aclk    : signal is "xilinx.com:signal:clock:1.0 s_axi_aclk CLK";
    attribute X_INTERFACE_PARAMETER of s_axi_aclk    : signal is "ASSOCIATED_BUSIF s_axi, ASSOCIATED_RESET s_axi_aresetn, FREQ_HZ 100000000";

    attribute X_INTERFACE_INFO      of s_axi_aresetn : signal is "xilinx.com:signal:reset:1.0 s_axi_aresetn RST";
    attribute X_INTERFACE_PARAMETER of s_axi_aresetn : signal is "POLARITY ACTIVE_LOW";

    attribute X_INTERFACE_INFO      of s_axi_awaddr  : signal is "xilinx.com:interface:aximm:1.0 s_axi AWADDR";
    attribute X_INTERFACE_INFO      of s_axi_awprot  : signal is "xilinx.com:interface:aximm:1.0 s_axi AWPROT";
    attribute X_INTERFACE_INFO      of s_axi_awvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi AWVALID";
    attribute X_INTERFACE_INFO      of s_axi_awready : signal is "xilinx.com:interface:aximm:1.0 s_axi AWREADY";
    attribute X_INTERFACE_INFO      of s_axi_wdata   : signal is "xilinx.com:interface:aximm:1.0 s_axi WDATA";
    attribute X_INTERFACE_INFO      of s_axi_wstrb   : signal is "xilinx.com:interface:aximm:1.0 s_axi WSTRB";
    attribute X_INTERFACE_INFO      of s_axi_wvalid  : signal is "xilinx.com:interface:aximm:1.0 s_axi WVALID";
    attribute X_INTERFACE_INFO      of s_axi_wready  : signal is "xilinx.com:interface:aximm:1.0 s_axi WREADY";
    attribute X_INTERFACE_INFO      of s_axi_bresp   : signal is "xilinx.com:interface:aximm:1.0 s_axi BRESP";
    attribute X_INTERFACE_INFO      of s_axi_bvalid  : signal is "xilinx.com:interface:aximm:1.0 s_axi BVALID";
    attribute X_INTERFACE_INFO      of s_axi_bready  : signal is "xilinx.com:interface:aximm:1.0 s_axi BREADY";
    attribute X_INTERFACE_INFO      of s_axi_araddr  : signal is "xilinx.com:interface:aximm:1.0 s_axi ARADDR";
    attribute X_INTERFACE_INFO      of s_axi_arprot  : signal is "xilinx.com:interface:aximm:1.0 s_axi ARPROT";
    attribute X_INTERFACE_INFO      of s_axi_arvalid : signal is "xilinx.com:interface:aximm:1.0 s_axi ARVALID";
    attribute X_INTERFACE_INFO      of s_axi_arready : signal is "xilinx.com:interface:aximm:1.0 s_axi ARREADY";
    attribute X_INTERFACE_INFO      of s_axi_rdata   : signal is "xilinx.com:interface:aximm:1.0 s_axi RDATA";
    attribute X_INTERFACE_INFO      of s_axi_rresp   : signal is "xilinx.com:interface:aximm:1.0 s_axi RRESP";
    attribute X_INTERFACE_INFO      of s_axi_rvalid  : signal is "xilinx.com:interface:aximm:1.0 s_axi RVALID";
    attribute X_INTERFACE_INFO      of s_axi_rready  : signal is "xilinx.com:interface:aximm:1.0 s_axi RREADY";

end entity celer_axi_probe;

architecture rtl of celer_axi_probe is

    signal awready_reg           : std_logic := '0';
    signal wready_reg            : std_logic := '0';
    signal bvalid_reg            : std_logic := '0';
    signal arready_reg           : std_logic := '0';
    signal rvalid_reg            : std_logic := '0';
    signal rdata_reg             : std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0) := (others => '0');

    signal write_enable_reg      : std_logic := '1';
    signal write_address_reg     : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0) := (others => '0');
    signal read_enable_reg       : std_logic := '1';
    signal read_address_reg      : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0) := (others => '0');

    signal scratch_reg           : std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0) := (others => '0');
    signal operand_a_reg         : std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0) := (others => '0');
    signal operand_b_reg         : std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0) := (others => '0');

    signal cycle_counter_reg     : unsigned(63 downto 0) := (others => '0');
    signal cycle_high_shadow_reg : std_logic_vector(31 downto 0) := (others => '0');

begin

    assert C_S_AXI_DATA_WIDTH = CELER_AXI_DATA_WIDTH
        report "celer_axi_probe: C_S_AXI_DATA_WIDTH must equal 32 bits"
        severity failure;

    assert C_S_AXI_ADDR_WIDTH >= CELER_AXI_PROBE_ADDR_WIDTH
        report "celer_axi_probe: C_S_AXI_ADDR_WIDTH must be at least 5 bits"
        severity failure;

    s_axi_awready <= awready_reg;
    s_axi_wready  <= wready_reg;
    s_axi_bresp   <= CELER_AXI_RESP_OKAY;
    s_axi_bvalid  <= bvalid_reg;
    s_axi_arready <= arready_reg;
    s_axi_rdata   <= rdata_reg;
    s_axi_rresp   <= CELER_AXI_RESP_OKAY;
    s_axi_rvalid  <= rvalid_reg;

    process_cycle_counter : process(s_axi_aclk)
    begin
        if rising_edge(s_axi_aclk) then
            if s_axi_aresetn = '0' then
                cycle_counter_reg <= (others => '0');
            else
                cycle_counter_reg <= cycle_counter_reg + 1;
            end if;
        end if;
    end process process_cycle_counter;

    -- 2-phase AXI4-Lite write channel (ARM IHI 0022E Sections A3.2.1, A3.3.1, A3.4.3)
    process_write_channel : process(s_axi_aclk)
        variable word_index : std_logic_vector(2 downto 0);
    begin
        if rising_edge(s_axi_aclk) then
            if s_axi_aresetn = '0' then
                awready_reg       <= '0';
                wready_reg        <= '0';
                bvalid_reg        <= '0';
                write_enable_reg  <= '1';
                write_address_reg <= (others => '0');
                scratch_reg       <= (others => '0');
                operand_a_reg     <= (others => '0');
                operand_b_reg     <= (others => '0');
            else
                if (awready_reg = '0' and s_axi_awvalid = '1' and s_axi_wvalid = '1' and write_enable_reg = '1') then
                    awready_reg       <= '1';
                    wready_reg        <= '1';
                    write_enable_reg  <= '0';
                    write_address_reg <= s_axi_awaddr;
                else
                    awready_reg <= '0';
                    wready_reg  <= '0';
                    if (s_axi_bready = '1' and bvalid_reg = '1') then
                        write_enable_reg <= '1';
                    end if;
                end if;

                if (awready_reg = '1' and s_axi_awvalid = '1' and wready_reg = '1' and s_axi_wvalid = '1') then
                    word_index := write_address_reg(CELER_AXI_PROBE_ADDR_WIDTH - 1 downto 2);
                    case word_index is
                        when CELER_AXI_PROBE_IDX_SCRATCH =>
                            scratch_reg   <= CELER_AXI_apply_wstrb(scratch_reg, s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_PROBE_IDX_OP_A =>
                            operand_a_reg <= CELER_AXI_apply_wstrb(operand_a_reg, s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_PROBE_IDX_OP_B =>
                            operand_b_reg <= CELER_AXI_apply_wstrb(operand_b_reg, s_axi_wdata, s_axi_wstrb);
                        when others =>
                            null;
                    end case;
                end if;

                if (awready_reg = '1' and s_axi_awvalid = '1' and wready_reg = '1' and s_axi_wvalid = '1' and bvalid_reg = '0') then
                    bvalid_reg <= '1';
                elsif (s_axi_bready = '1' and bvalid_reg = '1') then
                    bvalid_reg <= '0';
                end if;
            end if;
        end if;
    end process process_write_channel;

    -- 2-phase AXI4-Lite read channel with atomic CYCLE_HI latch (ARM IHI 0022E Fig. A3-4)
    process_read_channel : process(s_axi_aclk)
        variable word_index : std_logic_vector(2 downto 0);
    begin
        if rising_edge(s_axi_aclk) then
            if s_axi_aresetn = '0' then
                arready_reg           <= '0';
                read_enable_reg       <= '1';
                read_address_reg      <= (others => '0');
                rvalid_reg            <= '0';
                rdata_reg             <= (others => '0');
                cycle_high_shadow_reg <= (others => '0');
            else
                if (arready_reg = '0' and s_axi_arvalid = '1' and read_enable_reg = '1') then
                    arready_reg      <= '1';
                    read_enable_reg  <= '0';
                    read_address_reg <= s_axi_araddr;
                else
                    arready_reg <= '0';
                    if (rvalid_reg = '1' and s_axi_rready = '1') then
                        read_enable_reg <= '1';
                    end if;
                end if;

                if (arready_reg = '1' and s_axi_arvalid = '1' and rvalid_reg = '0') then
                    word_index := read_address_reg(CELER_AXI_PROBE_ADDR_WIDTH - 1 downto 2);
                    case word_index is
                        when CELER_AXI_PROBE_IDX_ID =>
                            rdata_reg <= CELER_AXI_PROBE_MAGIC_ID;
                        when CELER_AXI_PROBE_IDX_VERSION =>
                            rdata_reg <= CELER_AXI_PROBE_VERSION;
                        when CELER_AXI_PROBE_IDX_SCRATCH =>
                            rdata_reg <= scratch_reg;
                        when CELER_AXI_PROBE_IDX_CYCLE_LO =>
                            rdata_reg             <= std_logic_vector(cycle_counter_reg(31 downto 0));
                            cycle_high_shadow_reg <= std_logic_vector(cycle_counter_reg(63 downto 32));
                        when CELER_AXI_PROBE_IDX_CYCLE_HI =>
                            rdata_reg <= cycle_high_shadow_reg;
                        when CELER_AXI_PROBE_IDX_OP_A =>
                            rdata_reg <= operand_a_reg;
                        when CELER_AXI_PROBE_IDX_OP_B =>
                            rdata_reg <= operand_b_reg;
                        when CELER_AXI_PROBE_IDX_RES_XOR =>
                            rdata_reg <= operand_a_reg xor operand_b_reg;
                        when others =>
                            rdata_reg <= (others => '0');
                    end case;
                    rvalid_reg <= '1';
                elsif (rvalid_reg = '1' and s_axi_rready = '1') then
                    rvalid_reg <= '0';
                end if;
            end if;
        end if;
    end process process_read_channel;

end architecture rtl;
