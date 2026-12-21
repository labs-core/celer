--! @file      ascon.vhd
--! @brief     AXI4-Lite peripheral wrapper for the reusable NIST SP 800-232 Ascon core.
--! @see       ARM IHI 0022E (AMBA AXI4-Lite), NIST SP 800-232, AMD UG585, AMD UG994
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
use work.celer_ascon_package.all;

--! @brief   32-bit AXI4-Lite subordinate wrapping ascon_core at 0x43C1_0000 on Zynq M_AXI_GP0.
--! @see     ARM IHI 0022E Section B1.1, NIST SP 800-232, ISO/IEC 19790:2012 Section 7.9.7, FAA AC 20-148
--! @warning KEY, NONCE, EXPECTED_TAG, and DATA_IN registers are write-only (reads return zero)
--!          and are zeroized immediately after start/input handoff, completion, zeroize, or reset.
--! @warning s_axi_awprot and s_axi_arprot are intentionally unused (all access levels permitted).
entity celer_axi_ascon is
    generic (
        C_S_AXI_ADDR_WIDTH : integer  := 7;
        C_S_AXI_DATA_WIDTH : integer  := 32;
        ROUNDS_PER_CYCLE   : positive := 2;
        ENABLE_AEAD128     : boolean  := true;
        ENABLE_HASH256     : boolean  := true;
        ENABLE_XOF128      : boolean  := true;
        ENABLE_CXOF128     : boolean  := true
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

end entity celer_axi_ascon;

architecture rtl of celer_axi_ascon is

    signal awready_reg                  : std_logic := '0';
    signal wready_reg                   : std_logic := '0';
    signal bvalid_reg                   : std_logic := '0';
    signal arready_reg                  : std_logic := '0';
    signal rvalid_reg                   : std_logic := '0';
    signal rdata_reg                    : std_logic_vector(C_S_AXI_DATA_WIDTH - 1 downto 0) := (others => '0');

    signal write_enable_reg             : std_logic := '1';
    signal write_address_reg            : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0) := (others => '0');
    signal read_enable_reg              : std_logic := '1';
    signal read_address_reg             : std_logic_vector(C_S_AXI_ADDR_WIDTH - 1 downto 0) := (others => '0');

    -- Write-only SSP staging registers feeding ascon_core
    signal key_staging_reg              : std_logic_vector(127 downto 0) := (others => '0');
    signal nonce_staging_reg            : std_logic_vector(127 downto 0) := (others => '0');
    signal expected_tag_staging_reg     : std_logic_vector(127 downto 0) := (others => '0');
    signal input_data_staging_reg       : std_logic_vector(127 downto 0) := (others => '0');

    signal core_zeroize_reg             : std_logic := '0';
    signal core_start_reg               : std_logic := '0';
    signal core_mode_reg                : std_logic_vector(2 downto 0) := CELER_ASCON_MODE_AEAD128_ENCRYPT;
    signal core_has_associated_data_reg : std_logic := '0';
    signal core_customization_len_reg   : unsigned(8 downto 0) := (others => '0');

    signal core_input_valid_bytes_reg   : unsigned(4 downto 0) := (others => '0');
    signal core_input_last_reg          : std_logic := '0';
    signal core_input_valid_reg         : std_logic := '0';
    signal core_output_ready_reg        : std_logic := '0';
    signal core_squeeze_continue_reg    : std_logic := '0';
    signal core_done_prev_reg           : std_logic := '0';

    signal core_input_ready             : std_logic;
    signal core_output_data             : std_logic_vector(127 downto 0);
    signal core_output_valid_bytes      : unsigned(4 downto 0);
    signal core_output_last             : std_logic;
    signal core_output_valid            : std_logic;
    signal core_busy                    : std_logic;
    signal core_done                    : std_logic;
    signal core_error_invalid_cfg       : std_logic;
    signal core_tag                     : std_logic_vector(127 downto 0);
    signal core_tag_valid               : std_logic;
    signal core_tag_verified            : std_logic;

    signal status_word                  : std_logic_vector(31 downto 0);

begin

    assert C_S_AXI_DATA_WIDTH = CELER_AXI_DATA_WIDTH
        report "celer_axi_ascon: C_S_AXI_DATA_WIDTH must equal 32 bits"
        severity failure;

    assert C_S_AXI_ADDR_WIDTH >= CELER_AXI_ASCON_ADDR_WIDTH
        report "celer_axi_ascon: C_S_AXI_ADDR_WIDTH must be at least 7 bits"
        severity failure;

    ascon_nucleus : entity work.celer_ascon_core
        generic map (
            ROUNDS_PER_CYCLE => ROUNDS_PER_CYCLE,
            ENABLE_AEAD128   => ENABLE_AEAD128,
            ENABLE_HASH256   => ENABLE_HASH256,
            ENABLE_XOF128    => ENABLE_XOF128,
            ENABLE_CXOF128   => ENABLE_CXOF128
        )
        port map (
            clock                      => s_axi_aclk,
            reset_active_n             => s_axi_aresetn,
            zeroize                    => core_zeroize_reg,
            start                      => core_start_reg,
            mode                       => core_mode_reg,
            has_associated_data        => core_has_associated_data_reg,
            customization_length_bytes => core_customization_len_reg,
            key                        => key_staging_reg,
            nonce                      => nonce_staging_reg,
            expected_tag               => expected_tag_staging_reg,
            input_data                 => input_data_staging_reg,
            input_valid_bytes          => core_input_valid_bytes_reg,
            input_last                 => core_input_last_reg,
            input_valid                => core_input_valid_reg,
            input_ready                => core_input_ready,
            output_data                => core_output_data,
            output_valid_bytes         => core_output_valid_bytes,
            output_last                => core_output_last,
            output_valid               => core_output_valid,
            output_ready               => core_output_ready_reg,
            squeeze_continue           => core_squeeze_continue_reg,
            busy                       => core_busy,
            done                       => core_done,
            error_invalid_config       => core_error_invalid_cfg,
            tag                        => core_tag,
            tag_valid                  => core_tag_valid,
            tag_verified               => core_tag_verified
        );

    s_axi_awready <= awready_reg;
    s_axi_wready  <= wready_reg;
    s_axi_bresp   <= CELER_AXI_RESP_OKAY;
    s_axi_bvalid  <= bvalid_reg;
    s_axi_arready <= arready_reg;
    s_axi_rdata   <= rdata_reg;
    s_axi_rresp   <= CELER_AXI_RESP_OKAY;
    s_axi_rvalid  <= rvalid_reg;

    status_word <= "00000000000"
                 & std_logic_vector(to_unsigned(ROUNDS_PER_CYCLE, 5))
                 & "00"
                 & core_output_last
                 & std_logic_vector(core_output_valid_bytes)
                 & '0'
                 & core_error_invalid_cfg
                 & core_tag_verified
                 & core_tag_valid
                 & core_output_valid
                 & core_input_ready
                 & core_done
                 & core_busy;

    -- 2-phase AXI4-Lite write channel (ARM IHI 0022E Sections A3.2.1, A3.3.1, A3.4.3)
    process_write_channel : process(s_axi_aclk)
        variable word_index   : std_logic_vector(4 downto 0);
        variable masked_wdata : std_logic_vector(31 downto 0);
    begin
        if rising_edge(s_axi_aclk) then
            if s_axi_aresetn = '0' then
                awready_reg                  <= '0';
                wready_reg                   <= '0';
                bvalid_reg                   <= '0';
                write_enable_reg             <= '1';
                write_address_reg            <= (others => '0');
                key_staging_reg              <= (others => '0');
                nonce_staging_reg            <= (others => '0');
                expected_tag_staging_reg     <= (others => '0');
                input_data_staging_reg       <= (others => '0');
                core_zeroize_reg             <= '0';
                core_start_reg               <= '0';
                core_mode_reg                <= CELER_ASCON_MODE_AEAD128_ENCRYPT;
                core_has_associated_data_reg <= '0';
                core_customization_len_reg   <= (others => '0');
                core_input_valid_bytes_reg   <= (others => '0');
                core_input_last_reg          <= '0';
                core_input_valid_reg         <= '0';
                core_output_ready_reg        <= '0';
                core_squeeze_continue_reg    <= '0';
                core_done_prev_reg           <= '0';
            else
                -- Self-clearing single-cycle control strobes
                core_zeroize_reg      <= '0';
                core_start_reg        <= '0';
                core_input_valid_reg  <= '0';
                core_output_ready_reg <= '0';
                core_done_prev_reg    <= core_done;

                -- Scrub SSP staging registers on start acceptance, input handoff, zeroize, or done rising edge
                if core_start_reg = '1' then
                    key_staging_reg          <= (others => '0');
                    nonce_staging_reg        <= (others => '0');
                    expected_tag_staging_reg <= (others => '0');
                end if;
                if (core_input_valid_reg = '1') and (core_input_ready = '1') then
                    input_data_staging_reg <= (others => '0');
                end if;
                if (core_zeroize_reg = '1') or ((core_done = '1') and (core_done_prev_reg = '0')) then
                    key_staging_reg          <= (others => '0');
                    nonce_staging_reg        <= (others => '0');
                    expected_tag_staging_reg <= (others => '0');
                    input_data_staging_reg   <= (others => '0');
                end if;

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
                    word_index   := write_address_reg(CELER_AXI_ASCON_ADDR_WIDTH - 1 downto 2);
                    masked_wdata := CELER_AXI_apply_wstrb(x"00000000", s_axi_wdata, s_axi_wstrb);
                    case word_index is
                        when CELER_AXI_ASCON_IDX_CONTROL =>
                            core_start_reg               <= masked_wdata(0);
                            core_zeroize_reg             <= masked_wdata(1);
                            core_mode_reg                <= masked_wdata(4 downto 2);
                            core_has_associated_data_reg <= masked_wdata(5);
                            core_customization_len_reg   <= unsigned(masked_wdata(16 downto 8));
                            core_squeeze_continue_reg    <= masked_wdata(17);
                            if masked_wdata(1) = '1' then
                                key_staging_reg          <= (others => '0');
                                nonce_staging_reg        <= (others => '0');
                                expected_tag_staging_reg <= (others => '0');
                                input_data_staging_reg   <= (others => '0');
                            end if;

                        when CELER_AXI_ASCON_IDX_KEY_0 =>
                            key_staging_reg(31 downto 0)   <= CELER_AXI_apply_wstrb(key_staging_reg(31 downto 0), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_KEY_1 =>
                            key_staging_reg(63 downto 32)  <= CELER_AXI_apply_wstrb(key_staging_reg(63 downto 32), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_KEY_2 =>
                            key_staging_reg(95 downto 64)  <= CELER_AXI_apply_wstrb(key_staging_reg(95 downto 64), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_KEY_3 =>
                            key_staging_reg(127 downto 96) <= CELER_AXI_apply_wstrb(key_staging_reg(127 downto 96), s_axi_wdata, s_axi_wstrb);

                        when CELER_AXI_ASCON_IDX_NONCE_0 =>
                            nonce_staging_reg(31 downto 0)   <= CELER_AXI_apply_wstrb(nonce_staging_reg(31 downto 0), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_NONCE_1 =>
                            nonce_staging_reg(63 downto 32)  <= CELER_AXI_apply_wstrb(nonce_staging_reg(63 downto 32), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_NONCE_2 =>
                            nonce_staging_reg(95 downto 64)  <= CELER_AXI_apply_wstrb(nonce_staging_reg(95 downto 64), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_NONCE_3 =>
                            nonce_staging_reg(127 downto 96) <= CELER_AXI_apply_wstrb(nonce_staging_reg(127 downto 96), s_axi_wdata, s_axi_wstrb);

                        when CELER_AXI_ASCON_IDX_EXPTAG_0 =>
                            expected_tag_staging_reg(31 downto 0)   <= CELER_AXI_apply_wstrb(expected_tag_staging_reg(31 downto 0), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_EXPTAG_1 =>
                            expected_tag_staging_reg(63 downto 32)  <= CELER_AXI_apply_wstrb(expected_tag_staging_reg(63 downto 32), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_EXPTAG_2 =>
                            expected_tag_staging_reg(95 downto 64)  <= CELER_AXI_apply_wstrb(expected_tag_staging_reg(95 downto 64), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_EXPTAG_3 =>
                            expected_tag_staging_reg(127 downto 96) <= CELER_AXI_apply_wstrb(expected_tag_staging_reg(127 downto 96), s_axi_wdata, s_axi_wstrb);

                        when CELER_AXI_ASCON_IDX_DATA_IN_0 =>
                            input_data_staging_reg(31 downto 0)   <= CELER_AXI_apply_wstrb(input_data_staging_reg(31 downto 0), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_DATA_IN_1 =>
                            input_data_staging_reg(63 downto 32)  <= CELER_AXI_apply_wstrb(input_data_staging_reg(63 downto 32), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_DATA_IN_2 =>
                            input_data_staging_reg(95 downto 64)  <= CELER_AXI_apply_wstrb(input_data_staging_reg(95 downto 64), s_axi_wdata, s_axi_wstrb);
                        when CELER_AXI_ASCON_IDX_DATA_IN_3 =>
                            input_data_staging_reg(127 downto 96) <= CELER_AXI_apply_wstrb(input_data_staging_reg(127 downto 96), s_axi_wdata, s_axi_wstrb);

                        when CELER_AXI_ASCON_IDX_IN_CTRL =>
                            core_input_valid_bytes_reg <= unsigned(masked_wdata(4 downto 0));
                            core_input_last_reg        <= masked_wdata(5);
                            core_input_valid_reg       <= masked_wdata(8);

                        when CELER_AXI_ASCON_IDX_OUT_CTRL =>
                            core_output_ready_reg     <= masked_wdata(0);
                            core_squeeze_continue_reg <= masked_wdata(1);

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

    -- 2-phase AXI4-Lite read channel (ARM IHI 0022E Fig. A3-4)
    process_read_channel : process(s_axi_aclk)
        variable word_index : std_logic_vector(4 downto 0);
    begin
        if rising_edge(s_axi_aclk) then
            if s_axi_aresetn = '0' then
                arready_reg      <= '0';
                read_enable_reg  <= '1';
                read_address_reg <= (others => '0');
                rvalid_reg       <= '0';
                rdata_reg        <= (others => '0');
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
                    word_index := read_address_reg(CELER_AXI_ASCON_ADDR_WIDTH - 1 downto 2);
                    case word_index is
                        when CELER_AXI_ASCON_IDX_ID =>
                            rdata_reg <= CELER_AXI_ASCON_MAGIC_ID;
                        when CELER_AXI_ASCON_IDX_VERSION =>
                            rdata_reg <= CELER_AXI_ASCON_VERSION;
                        when CELER_AXI_ASCON_IDX_STATUS =>
                            rdata_reg <= status_word;
                        when CELER_AXI_ASCON_IDX_DATA_OUT_0 =>
                            rdata_reg <= core_output_data(31 downto 0);
                        when CELER_AXI_ASCON_IDX_DATA_OUT_1 =>
                            rdata_reg <= core_output_data(63 downto 32);
                        when CELER_AXI_ASCON_IDX_DATA_OUT_2 =>
                            rdata_reg <= core_output_data(95 downto 64);
                        when CELER_AXI_ASCON_IDX_DATA_OUT_3 =>
                            rdata_reg <= core_output_data(127 downto 96);
                        when CELER_AXI_ASCON_IDX_TAG_0 =>
                            rdata_reg <= core_tag(31 downto 0);
                        when CELER_AXI_ASCON_IDX_TAG_1 =>
                            rdata_reg <= core_tag(63 downto 32);
                        when CELER_AXI_ASCON_IDX_TAG_2 =>
                            rdata_reg <= core_tag(95 downto 64);
                        when CELER_AXI_ASCON_IDX_TAG_3 =>
                            rdata_reg <= core_tag(127 downto 96);
                        when others =>
                            -- Write-only SSP registers and unmapped offsets read as zero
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
