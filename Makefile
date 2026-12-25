# Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
# SPDX-License-Identifier: AGPL-3.0-or-later
# (C) 2026 Manoel Serafim — Unified top-level Makefile for celer

APPLICATION ?= bringup
VIVADO_BIN  ?=
VIVADO      := $(if $(VIVADO_BIN),$(VIVADO_BIN)/vivado,vivado)

ifeq ($(OS),Windows_NT)
  PYTHON           := python
  MAKE_DIRECTORY   = $(PYTHON) -c "import os,sys; [os.makedirs(path, exist_ok=True) for path in sys.argv[1:]]"
  REMOVE_DIRECTORY = $(PYTHON) -c "import shutil,sys; [shutil.rmtree(path, ignore_errors=True) for path in sys.argv[1:]]"
else
  MAKE_DIRECTORY   = mkdir -p
  REMOVE_DIRECTORY = rm -rf
endif

.PHONY: all simulation vivado-sim bitstream software documentation clean

all: simulation software

simulation:
	$(MAKE) -C hardware/test

vivado-sim:
	$(MAKE) -C hardware/test vivado-sim VIVADO_BIN="$(VIVADO_BIN)"

bitstream:
	@$(MAKE_DIRECTORY) build/hardware
	"$(VIVADO)" -mode batch -log build/hardware/vivado_build.log -journal build/hardware/vivado_build.jou -source hardware/scripts/build_bitstream.tcl

software:
	$(MAKE) -C software APPLICATION=$(APPLICATION)

documentation:
	doxygen Doxyfile

clean:
	@$(REMOVE_DIRECTORY) build
