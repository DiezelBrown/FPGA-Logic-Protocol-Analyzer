# FPGA Logic & Protocol Analyzer

## Project Overview

Designed and implemented an 8-channel FPGA-based logic analyzer using Verilog and the Digilent Basys 3. The system captures, stores, and decodes digital signals to help engineers troubleshoot embedded systems, identify communication errors, and analyze signal timing.

Unlike traditional software-based sampling, the FPGA enables parallel signal acquisition and deterministic hardware timing.

## Technical Specifications

| Feature | Specification |
|---|---|
| FPGA | Xilinx Artix-7 |
| Input Channels | 8 |
| Sampling Rates | 1, 5, 10, 25, 50, 100 MS/s |
| Maximum Sampling Resolution | 10 ns |
| Capture Depth | 131,072 samples |
| Trigger Modes | Rising edge, falling edge, pattern |
| Pre-Trigger Capture | 0%, 25%, 50%, 75% |
| UART Transfer Rate | 3 Mbps |
| Measured Transfer Time | 0.442 seconds |
| Protocol Decoding | UART, SPI, I2C |

## Engineering Challenge

One challenge was achieving an accurate 3 Mbps UART transmission rate using a 100 MHz FPGA clock. Integer clock division introduced a baud rate error of approximately 1.01%.

I implemented a fractional timing accumulator that alternates between 33 and 34 clock cycles per bit, achieving an average transmission rate of 3 Mbps while maintaining a single clock domain.

## Verification and Results

- Passed all 12 consolidated simulation tests.
- Verified over 1.4 million simulated sample comparisons with zero mismatches.
- Achieved timing closure with +3.349 ns setup slack.
- Utilized only 0.98% of available FPGA LUTs.
- Successfully captured simultaneous UART, SPI, I2C, and PWM signals on physical hardware.

Final 100 MS/s trigger alignment and automatic capture hardware retesting remain outstanding, with both verified in simulation.

## Hardware Validation

![Eight-Channel Hardware Validation](images/final_8channel_hardware_validation.png)

Actual hardware data captured at 10 MS/s, displaying eight digital channels simultaneously.

## Tools and Technologies

Verilog, SystemVerilog, Vivado, XSim, Python, NumPy, Matplotlib, ESP32, Git.
