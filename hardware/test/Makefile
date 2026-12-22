# Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
# SPDX-License-Identifier: AGPL-3.0-or-later
# (C) 2026 Manoel Serafim — GHDL and Vivado xsim verification Makefile (DO-254-6.2)

GHDL                := ghdl
GHDL_STANDARD_2008  := --std=08
GHDL_STANDARD_1993  := --std=93
BUILD_DIRECTORY     := ../../build/simulation
VIVADO_BIN          ?=
XVHDL               := $(if $(VIVADO_BIN),$(VIVADO_BIN)/xvhdl,xvhdl)
XELAB               := $(if $(VIVADO_BIN),$(VIVADO_BIN)/xelab,xelab)
XSIM                := $(if $(VIVADO_BIN),$(VIVADO_BIN)/xsim,xsim)
VIVADO_SIM_DIR      := ../../build/vivado_sim

ifeq ($(OS),Windows_NT)
  PYTHON           := python
  MAKE_DIRECTORY   = $(PYTHON) -c "import os,sys; [os.makedirs(path, exist_ok=True) for path in sys.argv[1:]]"
  REMOVE_DIRECTORY = $(PYTHON) -c "import shutil,sys; [shutil.rmtree(path, ignore_errors=True) for path in sys.argv[1:]]"
  WRITE_TEXT       = $(PYTHON) -c "import sys; open(sys.argv[1], 'w').write(sys.argv[2] + '\n')"
else
  MAKE_DIRECTORY   = mkdir -p
  REMOVE_DIRECTORY = rm -rf
  WRITE_TEXT       = sh -c 'printf "%s\n" "$$2" > "$$1"' _
endif

GHDL_WARNINGS := --warn-default-binding \
                 --warn-binding \
                 --warn-reserved \
                 --warn-library \
                 --warn-vital-generic \
                 --warn-delayed-checks \
                 --warn-body \
                 --warn-specs \
                 --warn-runtime-error \
                 --warn-shared \
                 --warn-hide \
                 --warn-unused \
                 --warn-others \
                 --warn-pure \
                 --warn-static \
                 -Werror

SOURCE_DIRECTORY    := ../source
RTL_SOURCES         := $(SOURCE_DIRECTORY)/axi/package.vhd \
                       $(SOURCE_DIRECTORY)/axi/probe.vhd \
                       $(SOURCE_DIRECTORY)/ascon/package.vhd \
                       $(SOURCE_DIRECTORY)/ascon/permutation.vhd \
                       $(SOURCE_DIRECTORY)/ascon/core.vhd \
                       $(SOURCE_DIRECTORY)/axi/ascon.vhd

TESTBENCH_SOURCES   := auxiliary/axi_lite_bfm.vhd \
                       auxiliary/kat.vhd \
                       suite/axi/probe.vhd \
                       suite/ascon/core.vhd \
                       suite/axi/ascon.vhd

.PHONY: all check-vhdl93 probe ascon axi-ascon vivado-sim waveform clean

all: check-vhdl93 probe ascon axi-ascon

# Verify all synthesizable RTL compiles under strict VHDL-1993 for Vivado IP Integrator
check-vhdl93:
	@$(REMOVE_DIRECTORY) $(BUILD_DIRECTORY)
	@$(MAKE_DIRECTORY) $(BUILD_DIRECTORY)
	$(GHDL) -a $(GHDL_STANDARD_1993) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) $(RTL_SOURCES)

probe: check-vhdl93
	@$(MAKE_DIRECTORY) $(BUILD_DIRECTORY)
	$(GHDL) -a $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) $(RTL_SOURCES) $(TESTBENCH_SOURCES)
	$(GHDL) -e $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) tb_celer_axi_probe
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_celer_axi_probe --assert-level=warning --vcd=$(BUILD_DIRECTORY)/tb_celer_axi_probe.vcd

ascon: check-vhdl93
	@$(MAKE_DIRECTORY) $(BUILD_DIRECTORY)
	$(GHDL) -a $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) $(RTL_SOURCES) $(TESTBENCH_SOURCES)
	$(GHDL) -e $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) tb_celer_ascon_core
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_celer_ascon_core -gCORE_ROUNDS_PER_CYCLE=1 --assert-level=warning --vcd=$(BUILD_DIRECTORY)/tb_celer_ascon_core.vcd
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_celer_ascon_core -gCORE_ROUNDS_PER_CYCLE=2 --assert-level=warning
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_celer_ascon_core -gCORE_ROUNDS_PER_CYCLE=4 --assert-level=warning

axi-ascon: check-vhdl93
	@$(MAKE_DIRECTORY) $(BUILD_DIRECTORY)
	$(GHDL) -a $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) $(RTL_SOURCES) $(TESTBENCH_SOURCES)
	$(GHDL) -e $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) tb_celer_axi_ascon
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_celer_axi_ascon --assert-level=warning --vcd=$(BUILD_DIRECTORY)/tb_celer_axi_ascon.vcd

vivado-sim:
	@$(REMOVE_DIRECTORY) $(VIVADO_SIM_DIR)
	@$(MAKE_DIRECTORY) $(VIVADO_SIM_DIR)
	@$(WRITE_TEXT) $(VIVADO_SIM_DIR)/ascon_r1.f "-generic_top CORE_ROUNDS_PER_CYCLE=1"
	@$(WRITE_TEXT) $(VIVADO_SIM_DIR)/ascon_r2.f "-generic_top CORE_ROUNDS_PER_CYCLE=2"
	@$(WRITE_TEXT) $(VIVADO_SIM_DIR)/ascon_r4.f "-generic_top CORE_ROUNDS_PER_CYCLE=4"
	cd $(VIVADO_SIM_DIR) && "$(XVHDL)" -work work $(addprefix ../../hardware/test/,$(RTL_SOURCES))
	cd $(VIVADO_SIM_DIR) && "$(XVHDL)" --2008 -work work $(addprefix ../../hardware/test/,$(RTL_SOURCES) $(TESTBENCH_SOURCES))
	cd $(VIVADO_SIM_DIR) && "$(XELAB)" -debug typical work.tb_celer_axi_probe -s sim_tb_celer_axi_probe
	cd $(VIVADO_SIM_DIR) && "$(XSIM)" sim_tb_celer_axi_probe -runall
	cd $(VIVADO_SIM_DIR) && "$(XELAB)" -debug typical -f ascon_r1.f work.tb_celer_ascon_core -s sim_tb_celer_ascon_core_r1
	cd $(VIVADO_SIM_DIR) && "$(XSIM)" sim_tb_celer_ascon_core_r1 -runall
	cd $(VIVADO_SIM_DIR) && "$(XELAB)" -debug typical -f ascon_r2.f work.tb_celer_ascon_core -s sim_tb_celer_ascon_core_r2
	cd $(VIVADO_SIM_DIR) && "$(XSIM)" sim_tb_celer_ascon_core_r2 -runall
	cd $(VIVADO_SIM_DIR) && "$(XELAB)" -debug typical -f ascon_r4.f work.tb_celer_ascon_core -s sim_tb_celer_ascon_core_r4
	cd $(VIVADO_SIM_DIR) && "$(XSIM)" sim_tb_celer_ascon_core_r4 -runall
	cd $(VIVADO_SIM_DIR) && "$(XELAB)" -debug typical work.tb_celer_axi_ascon -s sim_tb_celer_axi_ascon
	cd $(VIVADO_SIM_DIR) && "$(XSIM)" sim_tb_celer_axi_ascon -runall

waveform: all
	gtkwave $(BUILD_DIRECTORY)/tb_celer_ascon_core.vcd

clean:
	@$(REMOVE_DIRECTORY) $(BUILD_DIRECTORY) $(VIVADO_SIM_DIR)
