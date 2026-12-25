# celer

[![CI](https://github.com/labs-core/celer/actions/workflows/ci.yml/badge.svg)](https://github.com/labs-core/celer/actions/workflows/ci.yml)
![Standard](https://img.shields.io/badge/HDL%20%2F%20C-VHDL--93%20%2B%20C11-blue)
![License](https://img.shields.io/badge/license-AGPL--3.0--or--later-green)

Bare-metal Zynq-7020 (XC7Z020-CLG400-2) firmware and VHDL-93 platform.

## Purpose

Provides synthesizable VHDL-93 RTL (vendor-independent NIST SP 800-232 Ascon core and AMBA AXI4-Lite probe/Ascon subordinates), GHDL and Vivado verification testbenches, Vivado batch scripts, and freestanding C11/ARMv7-A Cortex-A9 firmware targeting the AMD Zynq-7020 SoC. Volatile JTAG loading leaves onboard QSPI flash and microSD storage unmodified, restoring stock firmware on power cycle. Bitstream synthesis and target execution require AMD Vivado/XSDB and Zynq-7020 hardware; host verification executes RTL simulation and firmware cross-compilation.

## Layout

```text
celer/
├── hardware/
│   ├── source/
│   │   ├── ascon/      Vendor-independent NIST SP 800-232 Ascon IP (package, permutation, core)
│   │   └── axi/        AMBA AXI4-Lite subordinate peripherals (package, probe, ascon)
│   ├── test/
│   │   ├── auxiliary/  Shared AXI4-Lite BFM and KAT helper packages
│   │   └── suite/      GHDL & Vivado xsim test suites (ascon/, axi/)
│   ├── constraints/    Board XDC timing constraints
│   └── scripts/        Vivado block design and timing-gated bitstream Tcl
├── software/
│   ├── include/
│   │   ├── standard/   Freestanding fixed-width types and status codes
│   │   ├── celer/      Public HAL & application headers (pl/, uart/, application/)
│   │   ├── define.h    Physical memory map and polling bounds
│   │   └── macro.h     Compiler attributes, ARMv7-A barriers, and MMIO
│   ├── source/
│   │   ├── hal/        Startup/vectors, UART1 driver, PL probe & Ascon drivers
│   │   └── application/ Bring-up self-test (APPLICATION=bringup)
│   ├── linker/         Z7020.ld DDR3 memory and stack layout
│   └── Makefile        LLVM Cortex-A9 bare-metal build
├── docs/               Referenced standards, datasheets, and board manuals
├── scripts/            Volatile XSDB JTAG loader (bitstream + ELF)
├── Makefile            Top-level build entry point
├── Doxyfile            Doxygen configuration
├── LICENSE             GNU Affero General Public License v3.0 or later
└── CONTRIBUTING.md     Contribution policy
```

## Installation

Required tools:

- LLVM (`clang`, `ld.lld`, `llvm-objcopy`, `llvm-objdump`) with `armv7a-none-eabi` target support
- GHDL (VHDL-93 / VHDL-2008)
- GNU Make
- Python 3
- Optional: Doxygen (`make documentation`), AMD Vivado and XSDB (`make vivado-sim`, `make bitstream`, JTAG load)

Build RTL simulation and bare-metal firmware:

```sh
make simulation
make software
```

## Usage

Primary commands:

- `make simulation` — checks VHDL-93 compatibility and runs GHDL testbenches (`build/simulation/`).
- `make vivado-sim` — compiles and runs the test suites under Vivado `xvhdl`/`xelab`/`xsim` (`build/vivado_sim/`).
- `make bitstream` — runs Vivado synthesis, implementation, timing/DRC/methodology signoff, and exports `build/hardware/celer.{bit,xsa}`.
- `make software` — cross-compiles Cortex-A9 firmware (`APPLICATION=bringup` by default) to `build/software/images/CELER.{elf,bin,dump,map}`.
- `make documentation` — generates Doxygen HTML and XML in `build/documentation/`.
- `make clean` — removes `build/`.
- `xsdb scripts/jtag_run.tcl` — loads bitstream and ELF over JTAG; attach UART1 at 115200 8N1 for console output.

Minimal host verification example:

```sh
make simulation
```

Expected output (final report lines):

```text
suite/axi/probe.vhd:316:9:@2115ns:(report note): PASS: tb_celer_axi_probe (T1..T8 + continuous AXI4-Lite protocol checker passed)
suite/ascon/core.vhd:947:9:@22385ns:(report note): PASS: tb_celer_ascon_core (ROUNDS_PER_CYCLE=1, T1..T10 NIST SP 800-232 + DO-254 coverage passed)
suite/axi/ascon.vhd:647:9:@15005ns:(report note): PASS: tb_celer_axi_ascon (T1..T7 AXI4-Lite BFM + NIST SP 800-232 KATs passed)
```

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. All contributions require acceptance of the [Core Labs Contributor License Agreement](https://core.onl/cla/).

## License

GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`).

Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs.

See [LICENSE](LICENSE) for the full license text. Third-party standards, datasheets, and reference manuals under `docs/references/` are excluded from this license and retain their respective upstream copyrights.
