# celer

Bare-metal Zynq-7020 (XC7Z020-CLG400-2) firmware and VHDL platform for the OpenSourceSDRLab PlutoSky-R1.

## Purpose

Provides synthesizable VHDL-93 RTL (AXI4-Lite probe and NIST SP 800-232 Ascon core), GHDL verification testbenches, Vivado batch scripts, and freestanding C11/ARMv7-A Cortex-A9 firmware for the PlutoSky-R1 board. Volatile JTAG loading leaves onboard QSPI flash and microSD storage unmodified, restoring stock firmware on power cycle. Bitstream synthesis and target execution require AMD Vivado/XSDB and physical hardware; host verification executes RTL simulation and firmware cross-compilation.

## Installation

Required tools:

- LLVM (`clang`, `ld.lld`, `llvm-objcopy`, `llvm-objdump`) with `armv7a-none-eabi` target support
- GHDL (VHDL-93 / VHDL-2008)
- GNU Make
- Python 3
- Optional: Doxygen (`make documentation`), AMD Vivado and XSDB (bitstream build and JTAG load)

Build RTL simulation and bare-metal firmware:

```sh
make simulation
make software
```

## Usage

Primary commands:

- `make simulation` — compiles VHDL-93 RTL and runs GHDL testbenches (`build/simulation/`).
- `make software` — cross-compiles Cortex-A9 firmware (`APPLICATION=bringup` by default) to `build/software/images/CELER.{elf,bin,dump,map}`.
- `make documentation` — generates Doxygen HTML and XML in `build/documentation/`.
- `make clean` — removes `build/`.
- `vivado -mode batch -source hardware/scripts/build_bitstream.tcl` — builds the FPGA bitstream (UNVERIFIED).
- `xsdb scripts/jtag_run.tcl` — loads bitstream and ELF over JTAG; attach DEBUG USB-C at 115200 8N1 for UART1 output (UNVERIFIED).

Minimal host verification example:

```sh
make simulation
```

Expected output (final report lines):

```text
tb_celer_axi_probe.vhd:311:9:@2115ns:(report note): PASS: tb_celer_axi_probe (T1..T8 + continuous AXI4-Lite protocol checker passed)
tb_ascon_core.vhd:670:9:@20345ns:(report note): PASS: tb_ascon_core (T1..T8 NIST SP 800-232 AEAD128, Hash256, XOF128, CXOF128 passed)
```

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. All contributions require acceptance of the [Core Labs Contributor License Agreement](https://core.onl/cla/).

## License

GNU Affero General Public License v3.0 or later (`AGPL-3.0-or-later`).

Copyright (C) 2026 Manoel Augusto de Souza Serafim - Core Labs.

See [LICENSE](LICENSE) for the full license text. Third-party standards, datasheets, and board manuals under `documentation/references/` are excluded from this license and retain their respective upstream copyrights.
