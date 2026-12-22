--! @file      ascon.vhd
--! @brief     AXI4-Lite BFM verification testbench for celer_axi_ascon (NIST SP 800-232).
--! @see       ARM IHI 0022E, NIST SP 800-232, RTCA DO-254 Section 6.2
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
use work.celer_tb_axi_lite_bfm.all;
use work.celer_tb_kat.all;

--! @brief Self-checking AXI4-Lite BFM testbench exercising the exact CPU MMIO sequence.
entity tb_celer_axi_ascon is
end entity tb_celer_axi_ascon;

architecture simulation of tb_celer_axi_ascon is

    constant C_CLOCK_PERIOD : time := 10 ns;

    signal clock           : std_logic := '0';
    signal reset_active_n  : std_logic := '0';
    signal simulation_done : boolean   := false;

    signal s_axi_awaddr    : std_logic_vector(CELER_AXI_ASCON_ADDR_WIDTH - 1 downto 0) := (others => '0');
    signal s_axi_awprot    : std_logic_vector(2 downto 0) := (others => '0');
    signal s_axi_awvalid   : std_logic := '0';
    signal s_axi_awready   : std_logic;

    signal s_axi_wdata     : std_logic_vector(31 downto 0) := (others => '0');
    signal s_axi_wstrb     : std_logic_vector(3 downto 0) := "1111";
    signal s_axi_wvalid    : std_logic := '0';
    signal s_axi_wready    : std_logic;

    signal s_axi_bresp     : std_logic_vector(1 downto 0);
    signal s_axi_bvalid    : std_logic;
    signal s_axi_bready    : std_logic := '0';

    signal s_axi_araddr    : std_logic_vector(CELER_AXI_ASCON_ADDR_WIDTH - 1 downto 0) := (others => '0');
    signal s_axi_arprot    : std_logic_vector(2 downto 0) := (others => '0');
    signal s_axi_arvalid   : std_logic := '0';
    signal s_axi_arready   : std_logic;

    signal s_axi_rdata     : std_logic_vector(31 downto 0);
    signal s_axi_rresp     : std_logic_vector(1 downto 0);
    signal s_axi_rvalid    : std_logic;
    signal s_axi_rready    : std_logic := '0';

begin

    clock <= not clock after C_CLOCK_PERIOD / 2 when not simulation_done else '0';

    device_under_test : entity work.celer_axi_ascon
        generic map (
            C_S_AXI_ADDR_WIDTH => CELER_AXI_ASCON_ADDR_WIDTH,
            C_S_AXI_DATA_WIDTH => CELER_AXI_DATA_WIDTH,
            ROUNDS_PER_CYCLE   => 2
        )
        port map (
            s_axi_aclk    => clock,
            s_axi_aresetn => reset_active_n,
            s_axi_awaddr  => s_axi_awaddr,
            s_axi_awprot  => s_axi_awprot,
            s_axi_awvalid => s_axi_awvalid,
            s_axi_awready => s_axi_awready,
            s_axi_wdata   => s_axi_wdata,
            s_axi_wstrb   => s_axi_wstrb,
            s_axi_wvalid  => s_axi_wvalid,
            s_axi_wready  => s_axi_wready,
            s_axi_bresp   => s_axi_bresp,
            s_axi_bvalid  => s_axi_bvalid,
            s_axi_bready  => s_axi_bready,
            s_axi_araddr  => s_axi_araddr,
            s_axi_arprot  => s_axi_arprot,
            s_axi_arvalid => s_axi_arvalid,
            s_axi_arready => s_axi_arready,
            s_axi_rdata   => s_axi_rdata,
            s_axi_rresp   => s_axi_rresp,
            s_axi_rvalid  => s_axi_rvalid,
            s_axi_rready  => s_axi_rready
        );

    -- Continuous AXI4-Lite protocol stability checker (ARM IHI 0022E Section A3.2.1)
    process_protocol_monitor : process(clock)
        variable previous_bvalid : std_logic := '0';
        variable previous_bresp  : std_logic_vector(1 downto 0) := "00";
        variable previous_rvalid : std_logic := '0';
        variable previous_rdata  : std_logic_vector(31 downto 0) := (others => '0');
        variable previous_rresp  : std_logic_vector(1 downto 0) := "00";
    begin
        if rising_edge(clock) then
            if reset_active_n = '0' then
                previous_bvalid := '0';
                previous_rvalid := '0';
            else
                if previous_bvalid = '1' then
                    assert s_axi_bvalid = '1' and s_axi_bresp = previous_bresp
                        report "AXI4-Lite violation: BVALID/BRESP unstable before BREADY"
                        severity failure;
                end if;
                if previous_rvalid = '1' then
                    assert s_axi_rvalid = '1' and s_axi_rdata = previous_rdata and s_axi_rresp = previous_rresp
                        report "AXI4-Lite violation: RVALID/RDATA/RRESP unstable before RREADY"
                        severity failure;
                end if;
                previous_bvalid := s_axi_bvalid and (not s_axi_bready);
                previous_bresp  := s_axi_bresp;
                previous_rvalid := s_axi_rvalid and (not s_axi_rready);
                previous_rdata  := s_axi_rdata;
                previous_rresp  := s_axi_rresp;
            end if;
        end if;
    end process process_protocol_monitor;

    process_stimulus : process

        procedure mmio_write(
            constant address      : in std_logic_vector(6 downto 0);
            constant data         : in std_logic_vector(31 downto 0);
            constant aw_delay     : in natural := 0;
            constant w_delay      : in natural := 0;
            constant bready_delay : in natural := 0
        ) is
        begin
            CELER_TB_axi_lite_write(
                clock,
                s_axi_awaddr, s_axi_awvalid, s_axi_awready,
                s_axi_wdata, s_axi_wstrb, s_axi_wvalid, s_axi_wready,
                s_axi_bresp, s_axi_bvalid, s_axi_bready,
                address, data, "1111", aw_delay, w_delay, bready_delay
            );
        end procedure mmio_write;

        procedure mmio_read(
            constant address      : in  std_logic_vector(6 downto 0);
            variable data         : out std_logic_vector(31 downto 0);
            constant rready_delay : in  natural := 0
        ) is
        begin
            CELER_TB_axi_lite_read(
                clock,
                s_axi_araddr, s_axi_arvalid, s_axi_arready,
                s_axi_rdata, s_axi_rresp, s_axi_rvalid, s_axi_rready,
                address, data, rready_delay
            );
        end procedure mmio_read;

        procedure poll_status_bit(
            constant bit_index  : in  natural;
            variable status_out : out std_logic_vector(31 downto 0)
        ) is
            variable status_value : std_logic_vector(31 downto 0);
            variable attempts     : natural := 0;
        begin
            loop
                mmio_read(CELER_AXI_ASCON_OFF_STATUS, status_value);
                exit when status_value(bit_index) = '1';
                attempts := attempts + 1;
                assert attempts < 200
                    report "Timeout polling ASCON_STATUS bit " & integer'image(bit_index)
                    severity failure;
            end loop;
            status_out := status_value;
        end procedure poll_status_bit;

        procedure push_stream_blocks(
            constant stream_bytes  : in celer_tb_byte_buffer_type;
            constant stream_length : in natural;
            constant rate_bytes    : in positive
        ) is
            variable status_value : std_logic_vector(31 downto 0);
            variable offset       : natural := 0;
            variable remaining    : natural := stream_length;
            variable chunk        : natural;
            variable ctrl_word    : std_logic_vector(31 downto 0);
        begin
            if remaining = 0 then
                poll_status_bit(2, status_value); -- input_ready
                mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_0, x"00000000");
                mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_1, x"00000000");
                if rate_bytes = 16 then
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_2, x"00000000");
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_3, x"00000000");
                end if;
                -- push=1 (bit 8), last=1 (bit 5), valid_bytes=0
                mmio_write(CELER_AXI_ASCON_OFF_IN_CTRL, x"00000120");
                return;
            end if;

            while remaining > 0 loop
                poll_status_bit(2, status_value); -- input_ready
                if remaining > rate_bytes then
                    chunk := rate_bytes;
                else
                    chunk := remaining;
                end if;

                mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_0, CELER_TB_pack_le32(stream_bytes, offset + 0, offset + chunk));
                mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_1, CELER_TB_pack_le32(stream_bytes, offset + 4, offset + chunk));
                if rate_bytes = 16 then
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_2, CELER_TB_pack_le32(stream_bytes, offset + 8, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_3, CELER_TB_pack_le32(stream_bytes, offset + 12, offset + chunk));
                end if;

                ctrl_word := (others => '0');
                ctrl_word(4 downto 0) := std_logic_vector(to_unsigned(chunk, 5));
                if remaining <= rate_bytes then
                    ctrl_word(5) := '1'; -- last
                end if;
                ctrl_word(8) := '1'; -- push
                mmio_write(CELER_AXI_ASCON_OFF_IN_CTRL, ctrl_word);

                offset    := offset + chunk;
                remaining := remaining - chunk;
            end loop;
        end procedure push_stream_blocks;

        procedure write_128_register_bank(
            constant base_off_0 : in std_logic_vector(6 downto 0);
            constant base_off_1 : in std_logic_vector(6 downto 0);
            constant base_off_2 : in std_logic_vector(6 downto 0);
            constant base_off_3 : in std_logic_vector(6 downto 0);
            constant bytes_16   : in celer_tb_byte_buffer_type
        ) is
        begin
            mmio_write(base_off_0, CELER_TB_pack_le32(bytes_16, 0, 16), 2, 0, 1); -- W-before-AW + BREADY stall
            mmio_write(base_off_1, CELER_TB_pack_le32(bytes_16, 4, 16), 0, 2, 0); -- AW-before-W
            mmio_write(base_off_2, CELER_TB_pack_le32(bytes_16, 8, 16));
            mmio_write(base_off_3, CELER_TB_pack_le32(bytes_16, 12, 16));
        end procedure write_128_register_bank;

        procedure run_aead_mmio_kat(
            constant key_hex         : in string;
            constant nonce_hex       : in string;
            constant ad_hex          : in string;
            constant plaintext_hex   : in string;
            constant expected_ct_hex : in string
        ) is
            constant ad_len        : natural             := ad_hex'length / 2;
            constant ct_len        : natural             := plaintext_hex'length / 2;
            constant key_bytes     : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(key_hex);
            constant nonce_bytes   : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(nonce_hex);
            constant ad_bytes      : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(ad_hex);
            constant pt_bytes      : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(plaintext_hex);
            constant exp_bytes     : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(expected_ct_hex);
            variable observed_ct   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable observed_pt   : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable observed_tag  : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable forged_tag    : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable status_value  : std_logic_vector(31 downto 0);
            variable ctrl_word     : std_logic_vector(31 downto 0);
            variable word_0        : std_logic_vector(31 downto 0);
            variable word_1        : std_logic_vector(31 downto 0);
            variable word_2        : std_logic_vector(31 downto 0);
            variable word_3        : std_logic_vector(31 downto 0);
            variable offset        : natural;
            variable remaining     : natural;
            variable chunk         : natural;
        begin
            -- 1. Encrypt
            write_128_register_bank(CELER_AXI_ASCON_OFF_KEY_0, CELER_AXI_ASCON_OFF_KEY_1, CELER_AXI_ASCON_OFF_KEY_2, CELER_AXI_ASCON_OFF_KEY_3, key_bytes);
            write_128_register_bank(CELER_AXI_ASCON_OFF_NONCE_0, CELER_AXI_ASCON_OFF_NONCE_1, CELER_AXI_ASCON_OFF_NONCE_2, CELER_AXI_ASCON_OFF_NONCE_3, nonce_bytes);

            -- Verify write-only SSP registers read as zero before start
            mmio_read(CELER_AXI_ASCON_OFF_KEY_0, word_0, 2);
            assert word_0 = x"00000000" report "SSP leak: KEY_0 readable!" severity failure;
            mmio_read(CELER_AXI_ASCON_OFF_NONCE_0, word_0);
            assert word_0 = x"00000000" report "SSP leak: NONCE_0 readable!" severity failure;

            ctrl_word := (others => '0');
            ctrl_word(0) := '1'; -- start
            ctrl_word(4 downto 2) := CELER_ASCON_MODE_AEAD128_ENCRYPT;
            if ad_len > 0 then
                ctrl_word(5) := '1';
            end if;
            mmio_write(CELER_AXI_ASCON_OFF_CONTROL, ctrl_word);

            if ad_len > 0 then
                push_stream_blocks(ad_bytes, ad_len, 16);
            end if;

            if ct_len = 0 then
                push_stream_blocks(CELER_TB_BYTE_BUFFER_ZERO, 0, 16);
            else
                offset    := 0;
                remaining := ct_len;
                while remaining > 0 loop
                    poll_status_bit(2, status_value); -- input_ready
                    if remaining > 16 then
                        chunk := 16;
                    else
                        chunk := remaining;
                    end if;
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_0, CELER_TB_pack_le32(pt_bytes, offset + 0, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_1, CELER_TB_pack_le32(pt_bytes, offset + 4, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_2, CELER_TB_pack_le32(pt_bytes, offset + 8, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_3, CELER_TB_pack_le32(pt_bytes, offset + 12, offset + chunk));

                    ctrl_word := (others => '0');
                    ctrl_word(4 downto 0) := std_logic_vector(to_unsigned(chunk, 5));
                    if remaining <= 16 then
                        ctrl_word(5) := '1';
                    end if;
                    ctrl_word(8) := '1';
                    mmio_write(CELER_AXI_ASCON_OFF_IN_CTRL, ctrl_word);

                    poll_status_bit(3, status_value); -- output_valid
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_0, word_0);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_1, word_1);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_2, word_2);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_3, word_3);
                    mmio_write(CELER_AXI_ASCON_OFF_OUT_CTRL, x"00000001"); -- pop

                    for b in 0 to chunk - 1 loop
                        if b < 4 then
                            observed_ct(offset + b) := word_0((8 * b) + 7 downto 8 * b);
                        elsif b < 8 then
                            observed_ct(offset + b) := word_1((8 * (b - 4)) + 7 downto 8 * (b - 4));
                        elsif b < 12 then
                            observed_ct(offset + b) := word_2((8 * (b - 8)) + 7 downto 8 * (b - 8));
                        else
                            observed_ct(offset + b) := word_3((8 * (b - 12)) + 7 downto 8 * (b - 12));
                        end if;
                    end loop;
                    offset    := offset + chunk;
                    remaining := remaining - chunk;
                end loop;
            end if;

            poll_status_bit(1, status_value); -- done
            assert status_value(4) = '1' report "AEAD encrypt: tag_valid not set" severity failure;
            mmio_read(CELER_AXI_ASCON_OFF_TAG_0, word_0);
            mmio_read(CELER_AXI_ASCON_OFF_TAG_1, word_1);
            mmio_read(CELER_AXI_ASCON_OFF_TAG_2, word_2);
            mmio_read(CELER_AXI_ASCON_OFF_TAG_3, word_3);
            for b in 0 to 3 loop
                observed_tag(b)      := word_0((8 * b) + 7 downto 8 * b);
                observed_tag(b + 4)  := word_1((8 * b) + 7 downto 8 * b);
                observed_tag(b + 8)  := word_2((8 * b) + 7 downto 8 * b);
                observed_tag(b + 12) := word_3((8 * b) + 7 downto 8 * b);
            end loop;

            if ct_len > 0 then
                for i in 0 to ct_len - 1 loop
                    assert observed_ct(i) = exp_bytes(i)
                        report "AEAD MMIO encrypt CT mismatch at byte " & integer'image(i)
                        severity failure;
                end loop;
            end if;
            for i in 0 to 15 loop
                assert observed_tag(i) = exp_bytes(ct_len + i)
                    report "AEAD MMIO encrypt TAG mismatch at byte " & integer'image(i)
                    severity failure;
            end loop;

            -- 2. Decrypt (valid tag)
            write_128_register_bank(CELER_AXI_ASCON_OFF_KEY_0, CELER_AXI_ASCON_OFF_KEY_1, CELER_AXI_ASCON_OFF_KEY_2, CELER_AXI_ASCON_OFF_KEY_3, key_bytes);
            write_128_register_bank(CELER_AXI_ASCON_OFF_NONCE_0, CELER_AXI_ASCON_OFF_NONCE_1, CELER_AXI_ASCON_OFF_NONCE_2, CELER_AXI_ASCON_OFF_NONCE_3, nonce_bytes);
            write_128_register_bank(CELER_AXI_ASCON_OFF_EXPTAG_0, CELER_AXI_ASCON_OFF_EXPTAG_1, CELER_AXI_ASCON_OFF_EXPTAG_2, CELER_AXI_ASCON_OFF_EXPTAG_3, observed_tag);

            ctrl_word := (others => '0');
            ctrl_word(0) := '1';
            ctrl_word(4 downto 2) := CELER_ASCON_MODE_AEAD128_DECRYPT;
            if ad_len > 0 then
                ctrl_word(5) := '1';
            end if;
            mmio_write(CELER_AXI_ASCON_OFF_CONTROL, ctrl_word);

            if ad_len > 0 then
                push_stream_blocks(ad_bytes, ad_len, 16);
            end if;

            if ct_len = 0 then
                push_stream_blocks(CELER_TB_BYTE_BUFFER_ZERO, 0, 16);
            else
                offset    := 0;
                remaining := ct_len;
                while remaining > 0 loop
                    poll_status_bit(2, status_value);
                    if remaining > 16 then
                        chunk := 16;
                    else
                        chunk := remaining;
                    end if;
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_0, CELER_TB_pack_le32(observed_ct, offset + 0, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_1, CELER_TB_pack_le32(observed_ct, offset + 4, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_2, CELER_TB_pack_le32(observed_ct, offset + 8, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_3, CELER_TB_pack_le32(observed_ct, offset + 12, offset + chunk));

                    ctrl_word := (others => '0');
                    ctrl_word(4 downto 0) := std_logic_vector(to_unsigned(chunk, 5));
                    if remaining <= 16 then
                        ctrl_word(5) := '1';
                    end if;
                    ctrl_word(8) := '1';
                    mmio_write(CELER_AXI_ASCON_OFF_IN_CTRL, ctrl_word);

                    poll_status_bit(3, status_value);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_0, word_0);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_1, word_1);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_2, word_2);
                    mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_3, word_3);
                    mmio_write(CELER_AXI_ASCON_OFF_OUT_CTRL, x"00000001");

                    for b in 0 to chunk - 1 loop
                        if b < 4 then
                            observed_pt(offset + b) := word_0((8 * b) + 7 downto 8 * b);
                        elsif b < 8 then
                            observed_pt(offset + b) := word_1((8 * (b - 4)) + 7 downto 8 * (b - 4));
                        elsif b < 12 then
                            observed_pt(offset + b) := word_2((8 * (b - 8)) + 7 downto 8 * (b - 8));
                        else
                            observed_pt(offset + b) := word_3((8 * (b - 12)) + 7 downto 8 * (b - 12));
                        end if;
                    end loop;
                    offset    := offset + chunk;
                    remaining := remaining - chunk;
                end loop;
            end if;

            poll_status_bit(1, status_value);
            assert status_value(5) = '1' report "AEAD MMIO decrypt: valid tag rejected" severity failure;
            if ct_len > 0 then
                for i in 0 to ct_len - 1 loop
                    assert observed_pt(i) = pt_bytes(i)
                        report "AEAD MMIO decrypt PT mismatch at byte " & integer'image(i)
                        severity failure;
                end loop;
            end if;

            -- 3. Decrypt (forged tag must clear tag_verified)
            forged_tag := observed_tag;
            forged_tag(15) := forged_tag(15) xor x"01";
            write_128_register_bank(CELER_AXI_ASCON_OFF_KEY_0, CELER_AXI_ASCON_OFF_KEY_1, CELER_AXI_ASCON_OFF_KEY_2, CELER_AXI_ASCON_OFF_KEY_3, key_bytes);
            write_128_register_bank(CELER_AXI_ASCON_OFF_NONCE_0, CELER_AXI_ASCON_OFF_NONCE_1, CELER_AXI_ASCON_OFF_NONCE_2, CELER_AXI_ASCON_OFF_NONCE_3, nonce_bytes);
            write_128_register_bank(CELER_AXI_ASCON_OFF_EXPTAG_0, CELER_AXI_ASCON_OFF_EXPTAG_1, CELER_AXI_ASCON_OFF_EXPTAG_2, CELER_AXI_ASCON_OFF_EXPTAG_3, forged_tag);

            ctrl_word := (others => '0');
            ctrl_word(0) := '1';
            ctrl_word(4 downto 2) := CELER_ASCON_MODE_AEAD128_DECRYPT;
            if ad_len > 0 then
                ctrl_word(5) := '1';
            end if;
            mmio_write(CELER_AXI_ASCON_OFF_CONTROL, ctrl_word);

            if ad_len > 0 then
                push_stream_blocks(ad_bytes, ad_len, 16);
            end if;
            if ct_len = 0 then
                push_stream_blocks(CELER_TB_BYTE_BUFFER_ZERO, 0, 16);
            else
                offset    := 0;
                remaining := ct_len;
                while remaining > 0 loop
                    poll_status_bit(2, status_value);
                    if remaining > 16 then
                        chunk := 16;
                    else
                        chunk := remaining;
                    end if;
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_0, CELER_TB_pack_le32(observed_ct, offset + 0, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_1, CELER_TB_pack_le32(observed_ct, offset + 4, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_2, CELER_TB_pack_le32(observed_ct, offset + 8, offset + chunk));
                    mmio_write(CELER_AXI_ASCON_OFF_DATA_IN_3, CELER_TB_pack_le32(observed_ct, offset + 12, offset + chunk));
                    ctrl_word := (others => '0');
                    ctrl_word(4 downto 0) := std_logic_vector(to_unsigned(chunk, 5));
                    if remaining <= 16 then
                        ctrl_word(5) := '1';
                    end if;
                    ctrl_word(8) := '1';
                    mmio_write(CELER_AXI_ASCON_OFF_IN_CTRL, ctrl_word);
                    poll_status_bit(3, status_value);
                    mmio_write(CELER_AXI_ASCON_OFF_OUT_CTRL, x"00000001");
                    offset    := offset + chunk;
                    remaining := remaining - chunk;
                end loop;
            end if;

            poll_status_bit(1, status_value);
            assert status_value(5) = '0' report "AEAD MMIO forged tag erroneously accepted" severity failure;
        end procedure run_aead_mmio_kat;

        procedure run_sponge_mmio_kat(
            constant mode_sel          : in std_logic_vector(2 downto 0);
            constant message_hex       : in string;
            constant customization_hex : in string;
            constant expected_hex      : in string
        ) is
            constant msg_len    : natural             := message_hex'length / 2;
            constant z_len      : natural             := customization_hex'length / 2;
            constant exp_len    : natural             := expected_hex'length / 2;
            constant msg_bytes  : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(message_hex);
            constant z_bytes    : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(customization_hex);
            constant exp_bytes  : celer_tb_byte_buffer_type := CELER_TB_hex_to_buffer(expected_hex);
            variable out_bytes  : celer_tb_byte_buffer_type := CELER_TB_BYTE_BUFFER_ZERO;
            variable ctrl_word  : std_logic_vector(31 downto 0);
            variable status_val : std_logic_vector(31 downto 0);
            variable word_0     : std_logic_vector(31 downto 0);
            variable word_1     : std_logic_vector(31 downto 0);
            variable produced   : natural := 0;
            variable take       : natural;
            variable more       : std_logic;
        begin
            ctrl_word := (others => '0');
            ctrl_word(0) := '1'; -- start
            ctrl_word(4 downto 2) := mode_sel;
            if mode_sel = CELER_ASCON_MODE_CXOF128 then
                ctrl_word(16 downto 8) := std_logic_vector(to_unsigned(z_len, 9));
            end if;
            mmio_write(CELER_AXI_ASCON_OFF_CONTROL, ctrl_word);

            if (mode_sel = CELER_ASCON_MODE_CXOF128) and (z_len > 0) then
                push_stream_blocks(z_bytes, z_len, 8);
            end if;
            push_stream_blocks(msg_bytes, msg_len, 8);

            while produced < exp_len loop
                poll_status_bit(3, status_val); -- output_valid
                mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_0, word_0);
                mmio_read(CELER_AXI_ASCON_OFF_DATA_OUT_1, word_1);

                if (exp_len - produced) > 8 then
                    take := 8;
                    more := '1';
                else
                    take := exp_len - produced;
                    more := '0';
                end if;

                for b in 0 to take - 1 loop
                    if b < 4 then
                        out_bytes(produced + b) := word_0((8 * b) + 7 downto 8 * b);
                    else
                        out_bytes(produced + b) := word_1((8 * (b - 4)) + 7 downto 8 * (b - 4));
                    end if;
                end loop;

                if mode_sel = CELER_ASCON_MODE_HASH256 then
                    mmio_write(CELER_AXI_ASCON_OFF_OUT_CTRL, x"00000001");
                else
                    ctrl_word := x"00000001";
                    ctrl_word(1) := more; -- atomic pop + squeeze_continue
                    mmio_write(CELER_AXI_ASCON_OFF_OUT_CTRL, ctrl_word);
                end if;

                produced := produced + take;
            end loop;

            poll_status_bit(1, status_val); -- done
            for i in 0 to exp_len - 1 loop
                assert out_bytes(i) = exp_bytes(i)
                    report "Sponge MMIO mismatch at byte " & integer'image(i)
                    severity failure;
            end loop;
        end procedure run_sponge_mmio_kat;

        variable read_word : std_logic_vector(31 downto 0);

    begin
        reset_active_n <= '0';
        for cycle in 1 to 6 loop
            wait until rising_edge(clock);
        end loop;
        reset_active_n <= '1';
        wait until rising_edge(clock);

        -- T1: Identification, version, and ROUNDS_PER_CYCLE discovery
        mmio_read(CELER_AXI_ASCON_OFF_ID, read_word);
        assert read_word = CELER_AXI_ASCON_MAGIC_ID report "T1 FAIL: ID mismatch" severity failure;
        mmio_read(CELER_AXI_ASCON_OFF_VERSION, read_word);
        assert read_word = CELER_AXI_ASCON_VERSION report "T1 FAIL: VERSION mismatch" severity failure;
        mmio_read(CELER_AXI_ASCON_OFF_STATUS, read_word);
        assert read_word(20 downto 16) = "00010" report "T1 FAIL: ROUNDS_PER_CYCLE != 2" severity failure;

        -- T2: NIST SP 800-232 AEAD[0] (empty AD + empty PT) & AEAD[580] over AXI4-Lite
        run_aead_mmio_kat(
            "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F",
            "",
            "",
            "4427D64B8E1E1451FC445960F0839BB0"
        );

        run_aead_mmio_kat(
            "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F",
            "000102030405060708090A0B0C0D0E0F101112",
            "000102030405060708090A0B0C0D0E0F10",
            "64AC72120E66A202433C618208B281F92987643DD59BD26F57C017368D058F9FDF"
        );

        -- T3: NIST SP 800-232 HASH[17] over AXI4-Lite
        run_sponge_mmio_kat(
            CELER_ASCON_MODE_HASH256,
            "000102030405060708090A0B0C0D0E0F10",
            "",
            "F149E99DD0F429599BB89B8079BF3F4DCA3F298EFEFCF9B1EA16FE84F9B8B6E2"
        );

        -- T4: NIST SP 800-232 XOF[2] (41-byte arbitrary squeeze) over AXI4-Lite
        run_sponge_mmio_kat(
            CELER_ASCON_MODE_XOF128,
            "0001",
            "",
            "A05383077AF971D3830BD37E7B981497A773D441DB077C6494CC73125953846EB6427FBA4CD308FF90A1"
        );

        -- T5: NIST SP 800-232 CXOF[100] over AXI4-Lite
        run_sponge_mmio_kat(
            CELER_ASCON_MODE_CXOF128,
            "000102",
            "00",
            "08595D9B5F7DB1544927CE5F05CEC35D0119F339BEB015598803251B4D1B56A8"
        );

        -- T6: Explicit zeroize via CONTROL bit 1
        mmio_write(CELER_AXI_ASCON_OFF_CONTROL, x"00000002");
        mmio_read(CELER_AXI_ASCON_OFF_STATUS, read_word);
        assert read_word(0) = '0' and read_word(1) = '0'
            report "T6 FAIL: zeroize did not leave core idle" severity failure;

        -- T7: Invalid configuration rejection over MMIO (invalid mode + CXOF |Z| > 256)
        mmio_write(CELER_AXI_ASCON_OFF_CONTROL, x"0000001D"); -- start=1, mode="111"
        mmio_read(CELER_AXI_ASCON_OFF_STATUS, read_word);
        assert read_word(6) = '1' and read_word(0) = '0' and read_word(1) = '0'
            report "T7 FAIL: invalid mode not flagged in STATUS.error_invalid_config" severity failure;

        mmio_write(CELER_AXI_ASCON_OFF_CONTROL, x"00010111"); -- start=1, mode=CXOF128, custom_len=257
        mmio_read(CELER_AXI_ASCON_OFF_STATUS, read_word);
        assert read_word(6) = '1' and read_word(0) = '0' and read_word(1) = '0'
            report "T7 FAIL: CXOF |Z|>256 not flagged in STATUS.error_invalid_config" severity failure;

        mmio_write(CELER_AXI_ASCON_OFF_CONTROL, x"00000002"); -- zeroize clears error flag
        mmio_read(CELER_AXI_ASCON_OFF_STATUS, read_word);
        assert read_word(6) = '0' and read_word(0) = '0'
            report "T7 FAIL: zeroize did not clear error_invalid_config" severity failure;

        report "PASS: tb_celer_axi_ascon (T1..T7 AXI4-Lite BFM + NIST SP 800-232 KATs passed)" severity note;
        simulation_done <= true;
        wait;
    end process process_stimulus;

end architecture simulation;
