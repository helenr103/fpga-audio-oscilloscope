# Register Block Test

Linux test program that checks communication between the HPS and the custom `reg_block` peripheral over the lightweight HPS-to-FPGA bridge, using `/dev/mem`.

## What it checks

- Reading the ID register
- Writing and reading back the Control register
- Reading the Status register
- Writing and reading back the Trigger Level register

## Build and run

```bash
make
```

Copy `reg_test` to the DE1-SoC, then run:

```bash
./reg_test
```

## Expected output

```
ID Register      = 0x4F53434F
Control Register = 0xA5A5A5A5
Status Register  = 0x00000000
Trigger Level    = 512
```

## Related hardware

`quartus/reg_block.vhd`, an Avalon-MM slave at bridge offset `0x00`.
