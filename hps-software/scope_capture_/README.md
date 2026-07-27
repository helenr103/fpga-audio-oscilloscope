# Scope Capture

Linux-side program for capturing waveform samples from the FPGA audio oscilloscope.

## Purpose

Reads captured samples from the FPGA sample RAM through the Avalon-MM sample RAM bridge.

Data path:

Audio CODEC -> acquisition.vhd -> sample_ram.vhd -> sample_ram_bridge.vhd -> HPS/Linux

## Build

Run:

make

## Run

On the DE1-SoC Linux terminal:

./scope_capture

## Output

The program outputs captured ADC/audio samples that can be transferred to a PC for plotting and signal analysis using Python.