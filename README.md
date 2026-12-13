# celer

Bare-metal Zynq-7020 (XC7Z020-CLG400-2) firmware and VHDL platform for the OpenSourceSDRLab PlutoSky-R1.

## Layout

```text
celer/
├── hardware/
│   ├── rtl/            Synthesizable VHDL (AXI4-Lite probe and reusable Ascon core)
│   ├── testbench/      GHDL verification testbenches and NIST SP 800-232 KATs
│   ├── constraints/    Board XDC timing constraints
│   └── scripts/        Vivado block design and bitstream batch Tcl
├── software/
│   ├── include/        Memory map, fixed-width types, ARMv7-A barriers and MMIO
│   ├── hal/            Startup/vectors, UART1 driver, PL AXI4-Lite probe driver
│   ├── application/    Entry hook and bring-up self-test (APPLICATION=bringup)
│   ├── linker/         Z7020.ld DDR3 memory and stack layout
│   └── Makefile        LLVM Cortex-A9 bare-metal build
├── documentation/      Referenced standards, datasheets, and board manuals
├── scripts/            Volatile XSDB JTAG loader (bitstream + ELF)
├── Makefile            Top-level build entry point
├── Doxyfile            Doxygen configuration
├── LICENSE             GNU General Public License v3.0
├── CLA.md              Contributor License Agreement (Copyright Assignment)
└── CONTRIBUTING.md     Contribution policy
```

## Usage

```sh
make simulation         # VHDL-93 check + GHDL simulation -> build/simulation/
make software           # Cortex-A9 firmware build        -> build/software/
make documentation      # Doxygen HTML/XML                -> build/documentation/
make clean              # Remove build/
```

Bitstream build and volatile JTAG run (leaves QSPI and microSD untouched; power-cycle to restore stock firmware):

```sh
vivado -mode batch -source hardware/scripts/build_bitstream.tcl
xsdb scripts/jtag_run.tcl
```

Connect the DEBUG USB-C port at 115200 8N1 for console output.

## License

Licensed under GNU GPL v3.0 ([LICENSE](LICENSE)). Contributions require copyright assignment under [CLA.md](CLA.md).
