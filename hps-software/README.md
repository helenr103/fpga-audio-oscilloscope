\# HPS Software - Simple Register Test



This folder contains the first ARM Linux application used to test communication between the DE1-SoC HPS and a custom FPGA Avalon-MM peripheral.



\## Hardware Connection



The FPGA design contains a custom Avalon-MM slave:



\- Component: `simple\_reg\_0`

\- Register value: `0x00000041` ('A')

\- Address:

&#x20; - HPS Lightweight Bridge: `0xFF200000`

&#x20; - Peripheral offset: `0x00000000`



Therefore the ARM processor reads the FPGA register at: 0xFF200000



\## Purpose



This program verifies:



ARM Cortex-A9 (Linux)

|

| HPS-to-FPGA Lightweight AXI Bridge

|

Avalon-MM Slave

|

simple\_reg VHDL peripheral



\## Building



From the `hps-software` directory:



```bash

make



This creates:



simple\_reg\_test



