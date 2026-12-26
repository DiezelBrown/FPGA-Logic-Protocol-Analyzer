# FPGA Logic & Protocol Analyzer

## Overview

I designed and built an 8-channel logic analyzer using Verilog and a Basys 3 FPGA. Logic analyzers are important in hardware development because they allow engineers to capture digital signals, troubleshoot communication protocols, identify timing issues, and verify system behavior.

The goal of this project was to gain hands-on experience with FPGA development, digital design, communication protocols, and hardware debugging.

## Specifications

- 8 digital input channels
- Configurable sampling rates from 1 to 100 MS/s
- 10 ns sampling interval at maximum speed
- 131,072-sample circular BRAM buffer
- Rising edge, falling edge, and pattern triggering
- 0%, 25%, 50%, and 75% pre-trigger capture
- Manual and automatic capture modes
- 3 Mbps UART data transfer
- Python waveform viewer with UART, SPI, and I2C decoding
- Frequency and pulse-width measurements

## Hardware Testing

![Hardware Validation](images/final_8channel_hardware_validation.png)

Eight-channel hardware capture at 10 MS/s displaying UART, SPI, I2C, and PWM signals generated using an ESP32 and connected peripherals.

## Results

- Passed all 12 final simulation tests.
- Verified over 1.4 million simulated sample comparisons with zero mismatches.
- Transferred a full capture in as little as 0.442 seconds.
- Achieved timing closure at 100 MHz with +3.349 ns setup slack.
- Utilized 0.98% of available FPGA LUTs.

Final 100 MS/s trigger alignment and automatic capture have been verified in simulation, with additional hardware retesting pending.

## Tools Used

Verilog, SystemVerilog, Vivado, Python, Basys 3, ESP32, and Git.
