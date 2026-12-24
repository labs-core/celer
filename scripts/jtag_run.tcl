# Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
# SPDX-License-Identifier: AGPL-3.0-or-later
# Volatile XSDB JTAG loader for PlutoSky-7020
# Usage: xsdb scripts/jtag_run.tcl

set script_directory [file dirname [file normalize [info script]]]
set root_directory   [file normalize "$script_directory/.."]
set bitstream_file   "$root_directory/build/hardware/celer.bit"
set hardware_archive "$root_directory/build/hardware/celer.xsa"
set elf_image        "$root_directory/build/software/images/CELER.elf"
set ps7_init_script  "$root_directory/build/hardware/ps7_init.tcl"

foreach required_file [list $bitstream_file $hardware_archive $elf_image] {
    if {![file exists $required_file]} {
        error "FAIL: Required artifact not found: $required_file"
    }
}

if {![file exists $ps7_init_script] || [file mtime $hardware_archive] > [file mtime $ps7_init_script]} {
    set unpack_directory "$root_directory/build/hardware/xsa_unpacked"
    file mkdir $unpack_directory
    exec python -c "import zipfile; zipfile.ZipFile('$hardware_archive').extract('ps7_init.tcl', '$unpack_directory')"
    file copy -force "$unpack_directory/ps7_init.tcl" $ps7_init_script
}

connect
targets -set -nocase -filter {name =~ "*APU*"}
rst -system
after 200

fpga -file $bitstream_file

source $ps7_init_script
ps7_init
ps7_post_config

targets -set -nocase -filter {name =~ "*ARM*#0*"}
dow $elf_image
con

puts "RUNNING: CELER.elf on Cortex-A9 #0. Open DEBUG UART at 115200 8N1."
disconnect
