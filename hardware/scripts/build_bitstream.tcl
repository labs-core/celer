# Copyright (C) Core Labs — Manoel Augusto de Souza Serafim. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
# Reproducible Vivado bitstream build for PlutoSky-7020 (XC7Z020-CLG400-2)
# Usage: vivado -mode batch -source hardware/scripts/build_bitstream.tcl

set script_directory   [file dirname [file normalize [info script]]]
set hardware_directory [file normalize "$script_directory/.."]
set root_directory     [file normalize "$hardware_directory/.."]
set output_directory   "$root_directory/build/hardware"
set vivado_directory   "$output_directory/vivado"
set report_directory   "$output_directory/reports"

file mkdir $vivado_directory
create_project celer_hardware $vivado_directory -part xc7z020clg400-2 -force
set_property target_language VHDL [current_project]

add_files -norecurse [list \
    "$hardware_directory/rtl/celer_axi_pkg.vhd" \
    "$hardware_directory/rtl/celer_axi_probe.vhd" \
]
add_files -fileset constrs_1 -norecurse [list "$hardware_directory/constraints/plutosky_7020.xdc"]

create_bd_design "celer_system"

# Zynq-7000 PS7 configured for PlutoSky-7020 (32-bit DDR3L, UART1 MIO 8..9, FCLK_CLK0 100 MHz)
create_bd_cell -type ip -vlnv xilinx.com:ip:processing_system7:5.5 sys_ps7
set_property -dict [list \
    CONFIG.PCW_PRESET_BANK0_VOLTAGE          {LVCMOS 3.3V} \
    CONFIG.PCW_PRESET_BANK1_VOLTAGE          {LVCMOS 1.8V} \
    CONFIG.PCW_PACKAGE_NAME                  {clg400} \
    CONFIG.PCW_UIPARAM_DDR_PARTNO            {MT41K256M16 RE-125} \
    CONFIG.PCW_UIPARAM_DDR_BUS_WIDTH         {32 Bit} \
    CONFIG.PCW_UIPARAM_DDR_USE_INTERNAL_VREF {0} \
    CONFIG.PCW_UIPARAM_DDR_TRAIN_WRITE_LEVEL {1} \
    CONFIG.PCW_UIPARAM_DDR_TRAIN_READ_GATE   {1} \
    CONFIG.PCW_FPGA0_PERIPHERAL_FREQMHZ      {100.0} \
    CONFIG.PCW_EN_CLK0_PORT                  {1} \
    CONFIG.PCW_EN_RST0_PORT                  {1} \
    CONFIG.PCW_USE_M_AXI_GP0                 {1} \
    CONFIG.PCW_UART1_PERIPHERAL_ENABLE       {1} \
    CONFIG.PCW_UART1_UART1_IO                {MIO 8 .. 9} \
    CONFIG.PCW_QSPI_PERIPHERAL_ENABLE        {1} \
    CONFIG.PCW_QSPI_GRP_SINGLE_SS_ENABLE     {1} \
    CONFIG.PCW_SD0_PERIPHERAL_ENABLE         {1} \
    CONFIG.PCW_SDIO_PERIPHERAL_FREQMHZ       {50} \
    CONFIG.PCW_ENET0_PERIPHERAL_ENABLE       {1} \
    CONFIG.PCW_ENET0_ENET0_IO                {MIO 16 .. 27} \
    CONFIG.PCW_ENET0_GRP_MDIO_ENABLE         {1} \
    CONFIG.PCW_ENET0_GRP_MDIO_IO             {MIO 52 .. 53} \
    CONFIG.PCW_USB0_PERIPHERAL_ENABLE        {1} \
    CONFIG.PCW_USB0_RESET_ENABLE             {1} \
    CONFIG.PCW_USB0_RESET_IO                 {MIO 46} \
    CONFIG.PCW_GPIO_MIO_GPIO_ENABLE          {1} \
    CONFIG.PCW_GPIO_MIO_GPIO_IO              {MIO} \
] [get_bd_cells sys_ps7]

apply_bd_automation -rule xilinx.com:bd_rule:processing_system7 -config { \
    make_external "FIXED_IO, DDR" \
    Master "Disable" \
    Slave "Disable" \
} [get_bd_cells sys_ps7]

create_bd_cell -type module -reference celer_axi_probe celer_probe_0

apply_bd_automation -rule xilinx.com:bd_rule:axi4 -config { \
    Clk_master {/sys_ps7/FCLK_CLK0 (100 MHz)} \
    Clk_slave  {Auto} \
    Clk_xbar   {Auto} \
    Master     {/sys_ps7/M_AXI_GP0} \
    Slave      {/celer_probe_0/s_axi} \
    ddr_seg    {Auto} \
    intc_ip    {New AXI Interconnect} \
    master_apm {0} \
} [get_bd_intf_pins celer_probe_0/s_axi]

# Pin probe base address to 0x43C0_0000 (matches software/include/directives.h CELER_PL_PROBE_BASE)
set_property offset 0x43C00000 [get_bd_addr_segs {sys_ps7/Data/SEG_celer_probe_0_reg0}]
set_property range  4K         [get_bd_addr_segs {sys_ps7/Data/SEG_celer_probe_0_reg0}]

validate_bd_design
save_bd_design

make_wrapper -files [get_files "$vivado_directory/celer_hardware.srcs/sources_1/bd/celer_system/celer_system.bd"] -top
add_files -norecurse "$vivado_directory/celer_hardware.gen/sources_1/bd/celer_system/hdl/celer_system_wrapper.vhd"
set_property top celer_system_wrapper [current_fileset]
update_compile_order -fileset sources_1

# Implement and enforce timing closure before bitstream generation (DO-254-6.3)
launch_runs impl_1 -to_step route_design -jobs 4
wait_on_run impl_1

if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "FAIL: impl_1 route_design did not reach 100% completion"
}

open_run impl_1

file mkdir $report_directory
report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose -max_paths 10 -file "$report_directory/timing_summary.rpt"
report_utilization    -hierarchical -file "$report_directory/utilization.rpt"
report_drc            -file "$report_directory/drc.rpt"
report_cdc            -details -file "$report_directory/cdc.rpt"

set worst_setup_slack [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set worst_hold_slack  [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -hold]]
puts "INFO: Timing closure check -> worst_setup_slack = $worst_setup_slack ns, worst_hold_slack = $worst_hold_slack ns"
if {$worst_setup_slack < 0.0 || $worst_hold_slack < 0.0} {
    error "FAIL: Timing closure failed (setup=$worst_setup_slack ns, hold=$worst_hold_slack ns). Bitstream aborted."
}

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1

if {[get_property PROGRESS [get_runs impl_1]] != "100%"} {
    error "FAIL: write_bitstream did not complete"
}

file copy -force "$vivado_directory/celer_hardware.runs/impl_1/celer_system_wrapper.bit" "$output_directory/celer.bit"
write_hw_platform -fixed -include_bit -force -file "$output_directory/celer.xsa"

puts "DONE: Reports   -> $report_directory"
puts "DONE: Bitstream -> $output_directory/celer.bit"
puts "DONE: Hardware  -> $output_directory/celer.xsa"
