# Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs
# SPDX-License-Identifier: AGPL-3.0-or-later
# (C) 2026 Manoel Serafim — Bare-metal Cortex-A9 LLVM build (DO-178C)

APPLICATION ?= bringup

SOFTWARE_DIRECTORY    := .
INCLUDE_DIRECTORY     := $(SOFTWARE_DIRECTORY)/include
SOURCE_DIRECTORY      := $(SOFTWARE_DIRECTORY)/source
HAL_DIRECTORY         := $(SOURCE_DIRECTORY)/hal
APPLICATION_ROOT      := $(SOURCE_DIRECTORY)/application
APPLICATION_DIRECTORY := $(APPLICATION_ROOT)/$(APPLICATION)
APPLICATION_MAKEFILE  := $(APPLICATION_DIRECTORY)/application.mk
LINKER_SCRIPT         := $(SOFTWARE_DIRECTORY)/linker/Z7020.ld

BUILD_DIRECTORY       := ../build/software
OBJECT_DIRECTORY      := $(BUILD_DIRECTORY)/objects/$(APPLICATION)
IMAGE_DIRECTORY       := $(BUILD_DIRECTORY)/images

ifeq ($(wildcard $(APPLICATION_MAKEFILE)),)
  $(error Unknown APPLICATION='$(APPLICATION)': missing $(APPLICATION_MAKEFILE))
endif

COMPILER := clang
LINKER   := ld.lld
OBJCOPY  := llvm-objcopy
OBJDUMP  := llvm-objdump

ifeq ($(OS),Windows_NT)
  PYTHON           := python
  MAKE_DIRECTORY   = $(PYTHON) -c "import os,sys; [os.makedirs(path, exist_ok=True) for path in sys.argv[1:]]"
  REMOVE_DIRECTORY = $(PYTHON) -c "import shutil,sys; [shutil.rmtree(path, ignore_errors=True) for path in sys.argv[1:]]"
else
  MAKE_DIRECTORY   = mkdir -p
  REMOVE_DIRECTORY = rm -rf
endif

EXECUTABLE_NAME := CELER
ELF_IMAGE       := $(IMAGE_DIRECTORY)/$(EXECUTABLE_NAME).elf
BINARY_IMAGE    := $(IMAGE_DIRECTORY)/$(EXECUTABLE_NAME).bin
DISASSEMBLY     := $(IMAGE_DIRECTORY)/$(EXECUTABLE_NAME).dump
MEMORY_MAP      := $(IMAGE_DIRECTORY)/$(EXECUTABLE_NAME).map

COMPILER_FLAGS := -Wall -Wextra -Werror \
                  -target armv7a-none-eabi -mcpu=cortex-a9 -marm -mfloat-abi=soft \
                  -O2 -std=c11 \
                  -ffreestanding -fno-builtin -nostdlib -ffunction-sections -fdata-sections \
                  -Waddress -Warray-bounds -Wcast-align -Wconversion \
                  -Wfloat-equal -Wformat -Wimplicit-function-declaration \
                  -Wmissing-prototypes -Wnull-dereference -Wshadow \
                  -Wsign-compare -Wstrict-aliasing -Wuninitialized \
                  -Wunused-variable -MMD -MP -g \
                  -I$(INCLUDE_DIRECTORY)

ASSEMBLER_FLAGS := -target armv7a-none-eabi -mcpu=cortex-a9 -marm -mfloat-abi=soft -g
LINKER_FLAGS    := -T $(LINKER_SCRIPT) -nostdlib --gc-sections -Map=$(MEMORY_MAP)

recursive_wildcard = $(foreach directory,$(wildcard $(1:=/*)),$(call recursive_wildcard,$(directory),$2) $(filter $(subst *,%,$2),$(directory)))

.DEFAULT_GOAL := all

APPLICATION_C_SOURCES :=
APPLICATION_CFLAGS    :=
include $(APPLICATION_MAKEFILE)
COMPILER_FLAGS += $(APPLICATION_CFLAGS)

C_SOURCES        := $(call recursive_wildcard,$(HAL_DIRECTORY),*.c) $(APPLICATION_C_SOURCES)
ASSEMBLY_SOURCES := $(call recursive_wildcard,$(HAL_DIRECTORY),*.S)

OBJECTS      := $(patsubst $(SOURCE_DIRECTORY)/%.S,$(OBJECT_DIRECTORY)/%.o,$(ASSEMBLY_SOURCES))
OBJECTS      += $(patsubst $(SOURCE_DIRECTORY)/%.c,$(OBJECT_DIRECTORY)/%.o,$(C_SOURCES))
DEPENDENCIES := $(OBJECTS:.o=.d)

all: $(ELF_IMAGE) $(BINARY_IMAGE) $(DISASSEMBLY)

$(ELF_IMAGE): $(OBJECTS) $(LINKER_SCRIPT)
	@$(MAKE_DIRECTORY) $(dir $@)
	$(LINKER) $(LINKER_FLAGS) -o $@ $(OBJECTS)

$(BINARY_IMAGE): $(ELF_IMAGE)
	$(OBJCOPY) -O binary $< $@

$(DISASSEMBLY): $(ELF_IMAGE)
	$(OBJDUMP) -d -S $< > $@

$(OBJECT_DIRECTORY)/%.o: $(SOURCE_DIRECTORY)/%.c
	@$(MAKE_DIRECTORY) $(dir $@)
	$(COMPILER) $(COMPILER_FLAGS) -c $< -o $@

$(OBJECT_DIRECTORY)/%.o: $(SOURCE_DIRECTORY)/%.S
	@$(MAKE_DIRECTORY) $(dir $@)
	$(COMPILER) $(ASSEMBLER_FLAGS) -c $< -o $@

clean:
	@$(REMOVE_DIRECTORY) $(BUILD_DIRECTORY)

.PHONY: all clean
-include $(DEPENDENCIES)
