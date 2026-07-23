\# reg\_test



A simple ARM Linux test application for verifying communication between the

HPS and the custom FPGA Avalon-MM register block.



\## Purpose



This program runs on the ARM Cortex-A9 processor under Linux and accesses the

FPGA peripheral through the HPS Lightweight (LW) bridge using `/dev/mem`.



It verifies:



\- Reading the ID register

\- Writing and reading back the Control register

\- Reading the Status register

\- Writing and reading back the Trigger Level register



\## Build



```bash

make

```



\## Run



Copy the executable to the DE1-SoC Linux system and execute:



```bash

./reg\_test

```



\## Expected Output



Example:



```

ID Register      = 0x4F53434F

Control Register = 0xA5A5A5A5

Status Register  = 0x00000000

Trigger Level    = 512

```



\## Related Hardware



\- `quartus/reg\_block.vhd`

\- Intel Platform Designer (Avalon-MM slave)

\- HPS Lightweight Bridge

