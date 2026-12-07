# Copyright (C) Core Labs — Manoel Augusto de Souza Serafim. All rights reserved.
# SPDX-License-Identifier: GPL-3.0-only
# (C) 2026 Manoel Serafim â€” GHDL verification Makefile (DO-254-6.2)

GHDL                := ghdl
GHDL_STANDARD_2008  := --std=08
GHDL_STANDARD_1993  := --std=93
BUILD_DIRECTORY     := ../../build/simulation

ifeq ($(OS),Windows_NT)
  PYTHON           := python
  MAKE_DIRECTORY   = $(PYTHON) -c "import os,sys; [os.makedirs(path, exist_ok=True) for path in sys.argv[1:]]"
  REMOVE_DIRECTORY = $(PYTHON) -c "import shutil,sys; [shutil.rmtree(path, ignore_errors=True) for path in sys.argv[1:]]"
else
  MAKE_DIRECTORY   = mkdir -p
  REMOVE_DIRECTORY = rm -rf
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

RTL_DIRECTORY       := ../rtl
RTL_SOURCES         := $(RTL_DIRECTORY)/celer_axi_pkg.vhd \
                       $(RTL_DIRECTORY)/celer_axi_probe.vhd \
                       $(RTL_DIRECTORY)/ascon/ascon_package.vhd \
                       $(RTL_DIRECTORY)/ascon/ascon_permutation.vhd \
                       $(RTL_DIRECTORY)/ascon/ascon_core.vhd

TESTBENCH_SOURCES   := tb_axi_lite_bfm_pkg.vhd \
                       tb_celer_axi_probe.vhd \
                       tb_ascon_core.vhd

.PHONY: all check-vhdl93 probe ascon waveform clean

all: check-vhdl93 probe ascon

# Verify all synthesizable RTL compiles under strict VHDL-1993 for Vivado IP Integrator
check-vhdl93:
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
	$(GHDL) -e $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) $(GHDL_WARNINGS) tb_ascon_core
	$(GHDL) -r $(GHDL_STANDARD_2008) --workdir=$(BUILD_DIRECTORY) tb_ascon_core --assert-level=warning --vcd=$(BUILD_DIRECTORY)/tb_ascon_core.vcd

waveform: all
	gtkwave $(BUILD_DIRECTORY)/tb_ascon_core.vcd

clean:
	@$(REMOVE_DIRECTORY) $(BUILD_DIRECTORY)
