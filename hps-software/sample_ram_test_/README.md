# Sample RAM Bridge Test

Linux test program that reads the first 10 samples of the oscilloscope buffer to verify HPS access to the FPGA sample RAM.

## Data path

```
acquisition -> sample_ram -> sample_ram_bridge -> lightweight bridge -> HPS Linux
```

## Address map

`sample_ram_bridge` starts at `0xFF200010`.

| Offset from `0xFF200000` | Register |
|---|---|
| `0x10` | Sample address |
| `0x14` | Sample data (12-bit) |

## Build and run

1. Program the FPGA with the latest `.sof`.
2. Boot Linux on the DE1-SoC.
3. Run `make`, then copy `sample_ram_test` to the board.
4. Run `./sample_ram_test`.

## Expected output

The values depend on the audio in the buffer at the time. For example:

```
Sample RAM bridge test
---------------------
Address 0 : Data = 0x812 (2066)
Address 1 : Data = 0x814 (2068)
Address 2 : Data = 0x810 (2064)
...
```
