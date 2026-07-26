# Sample RAM Bridge Test



This program verifies HPS access to the FPGA oscilloscope sample RAM.



## Hardware Path Tested


```
HPS Linux

↓

Avalon-MM Lightweight Bridge

↓

sample_ram_bridge

↓

sample_ram

↓

Acquisition buffer
```




## Address Map



sample\_ram\_bridge base address: 0xFF200010





Registers:


```
| Offset |    Register    |

|--------|----------------|

|  0x10  | Sample address |

|  0x14  |  Sample data   |
```




## Test Procedure



1\. Program FPGA with latest `.sof`

2\. Boot Linux on DE1-SoC

3\. Copy executable to SD card

4\. Run: ./sample\_ram\_test





## Expected Output



The returned values should correspond to the samples currently stored in the oscilloscope sample buffer.



Example: Sample RAM bridge test



Address 0: Data = 0x812

Address 1: Data = 0x814

Address 2: Data = 0x810

…





## Purpose



This test confirms:



\- Avalon-MM communication works

\- HPS can access FPGA peripherals

\- sample RAM read path works

\- oscilloscope samples can eventually be transferred to the Python GUI



