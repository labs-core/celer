# Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
# SPDX-License-Identifier: AGPL-3.0-or-later
# (C) 2026 Manoel Serafim â€” Unified top-level Makefile for celer

APPLICATION ?= bringup

ifeq ($(OS),Windows_NT)
  PYTHON           := python
  REMOVE_DIRECTORY = $(PYTHON) -c "import shutil,sys; [shutil.rmtree(path, ignore_errors=True) for path in sys.argv[1:]]"
else
  REMOVE_DIRECTORY = rm -rf
endif

.PHONY: all simulation software documentation clean

all: simulation software

simulation:
	$(MAKE) -C hardware/testbench

software:
	$(MAKE) -C software APPLICATION=$(APPLICATION)

documentation:
	doxygen Doxyfile

clean:
	@$(REMOVE_DIRECTORY) build
