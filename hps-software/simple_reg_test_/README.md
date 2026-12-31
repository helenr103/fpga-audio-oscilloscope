# Simple Register Test

The first HPS-to-FPGA communication test for this project. It reads one fixed value from a minimal Avalon-MM peripheral.

`simple_reg` has since been replaced by `reg_block` in the Platform Designer system, so this program is kept as a record of the bring-up process. Use `reg_test` to check the current design.

## Hardware

- Peripheral: `quartus/simple_reg.vhd`
- Register value: `0x00000041` ("A")
- Address: `0xFF200000` (lightweight bridge base, offset `0x00`)

## Data path

```
simple_reg -> Avalon-MM -> lightweight bridge -> ARM Cortex-A9 (Linux)
```

## Build

```bash
make
```

This creates `simple_reg_test`.
