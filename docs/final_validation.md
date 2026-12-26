# Final validation — Basys 3

December 26, 2026

## Build and timing

The [released image](../hardware/basys3_top.bit) matches the [archived SHA-256](basys3-build-2026-12-26/bitstream.sha256). All eight RTL files, the wrapper and the XDC matched the [December 26 build input hashes](basys3-build-2026-12-26/sources.sha256). The older December 15 project output has a different hash. The saved board recordings do not identify the programmed bitstream by hash.

From the repository root in a Vivado 2026.2 command shell, run `vivado -mode batch -source hardware/build.tcl`. The [script](../hardware/build.tcl) targets xc7a35tcpg236-1 with top basys3_top. Inspect build/timing.rpt and build/drc.rpt before programming build/basys3_top.bit. The script selects exactly the ten inputs in the source manifest. An independent rebuild has not completed successfully. The standalone rebuild attempt stopped before synthesis when Vivado could not initialize its utilization dashboard gadget (filemgmt 56-353). The results below come from the archived build. The original XPR has a stale reference to basys3_constraints.v. The archived synthesis log lists only the eight rtl/*.v files and [board wrapper](../hardware/basys3_top.v). The [XDC](../hardware/basys3_constraints.xdc) supplies pin assignments and the 10 ns clock.

| December 26 Vivado report | Result |
| --- | --- |
| [Synthesis](basys3-build-2026-12-26/synthesis.rpt) | 204 LUTs, 273 registers |
| [Routed utilization](basys3-build-2026-12-26/utilization.rpt) | 203/20,800 LUTs, 277/41,600 registers, 32/50 BRAM tiles |
| [Routing](basys3-build-2026-12-26/routing.rpt) | 647/647 routable nets routed, zero routing errors |
| [Timing](basys3-build-2026-12-26/timing.rpt) | WNS +3.349 ns, WHS +0.078 ns, TNS and THS 0 ns |
| [Design rules](basys3-build-2026-12-26/drc.rpt) | Zero violations |

Timing applies to constrained paths. [Check timing](basys3-build-2026-12-26/constraints.rpt) lists 29 inputs and 17 outputs without external delays. The [methodology report](basys3-build-2026-12-26/methodology.rpt) also flags 16 RAM timing warnings. Timing closure alone cannot establish physical trigger alignment.

## Simulation

Run these commands from the repository root in the Vivado command shell.

```text
xvlog rtl/capture_buffer.v rtl/capture_fsm.v rtl/input_sampler.v rtl/logic_analyzer_top.v rtl/sample_controller.v rtl/trigger_engine.v rtl/uart_offload.v rtl/uart_tx.v hardware/basys3_top.v
xvlog -sv tb/final_validation_tb.sv
xelab final_validation_tb -s validation
xsim validation -runall
```

The [testbench](../tb/final_validation_tb.sv) uses a five-clock debounce interval. [XSim results](simulation.txt) show 32 intervals per rate at 100, 50, 25, 10, 5 and 1 MS/s. At both 100 and 10 MS/s the trigger indices were 0, 32,768, 65,536 and 98,304. Each case checked 131,072 samples.

One manual and two automatic transfers passed byte comparison (393,216 bytes total). Each 8N1 transfer used 873,813 short bits at 33 clocks and 436,907 long bits at 34 clocks. Active transmission took 436.906670 ms per buffer, equivalent to 2,999,999.977 baud excluding gaps. Button bounce, busy interlock, two automatic transfers and a third arm passed in simulation.

## Physical hardware

![Eight simultaneous channels at 10 MS/s](../images/final_8channel_hardware_validation.png)

The plot was regenerated from `final_manual_v2.bin` at 10 MS/s. It shows 1.05 to 1.86 ms of the 13.1072 ms recording. CH0 and CH1 carry I2C, CH2 through CH5 carry SPI, CH6 carries UART and **CH7 carries PWM**. Across the full buffer, CH7 averaged 1.000 kHz with a mean HIGH time of 499.99 µs.

At **3 Mbps**, the three measured UART transfer times for 131,072 bytes were **0.457 s, 0.442 s, and 0.445 s**. These are physical transfer times. The simulated active bit time above excludes gaps.

### Physical pre-trigger validation

| Pre-trigger | CH7 result at 10 MS/s |
| --- | --- |
| 0% | First sample HIGH, next rising edge at index 10,000 |
| 25% | Rising edge at index 32,768 |
| 50% | Rising edge at index 65,536 |
| 75% | Rising edge at index 98,304 |

All four settings passed. The zero setting starts HIGH, so the buffer contains no preceding LOW sample. The other three recordings show LOW immediately before the specified index and HIGH at that index.

### Earlier tests and recording details

The [initial ESP32 recording](../images/hardware_capture.png) used CH0 at 10 MS/s and 115200 baud. The 131,072-byte buffer spans 13.1072 ms. The measured frequency was 1.00 kHz and the mean HIGH time was 499.99 µs. This screenshot predates the 3 Mbaud wrapper.

The following observations come from local raw buffers. Each byte represents one sample, with CH7 in bit 7. Indices start at zero. Files have no rate or baud metadata. Rate labels follow the recording names and test settings.

| Recording | Observed result |
| --- | --- |
| final_manual.bin | All zeros. Excluded from successful tests. |
| final_pre0.bin | CH7 HIGH at index 0, next rising edge at 10,000. |
| final_manual_v2.bin, final_pre50.bin, final_pre75.bin | CH7 rose at 32,768, 65,536 and 98,304 respectively. Each file contained 131,072 bytes. |
| trigger_rising.bin, trigger_falling.bin | CH7 rose and fell respectively at 32,768. |
| capture_1msps, 5msps, 25msps and 50msps | CH7 rose at 32,768 in each recording. |
| capture_100msps.bin | CH7 rose at 32,767, one sample early. |

The recordings establish sample positions. They do not independently measure UART line timing or verify all eight channels and protocol decoders against known traffic.

## Outstanding board tests

Automatic capture and 100 MS/s trigger alignment passed in simulation. Both still need physical verification with the final bitstream. An unresolved COM4 serial communication error interrupted the 100 MS/s retest. The error does not establish an RTL failure.

1. **100 MS/s alignment.** Program the archived image. Drive CH7 (G3) with a known 3.3 V square wave and common ground. Reset with U18. Set SW7 through SW0 to `00111000` for CH7 rising at 100 MS/s. Leave LED15:14 at 01 (25%). Press T18 and wait for LED8. Run `python software/uart_receiver.py --port COM4 --baud 3000000` with pySerial and the actual port, then press T17 within five seconds. Repeat with separate files. Require 131,072 bytes each, bit 7 LOW at 32,767 and HIGH at 32,768.
2. **Automatic capture.** Reset and keep the same signal. Run `python software/uart_receiver.py --port COM4 --baud 3000000 --continuous` before pressing U17. Check LED11, two complete 131,072-byte buffers in order, and a third arm on LED13:12. Pause the stimulus after the second trigger to observe rearming. Verify both trigger positions and check for missing or repeated data. Stop the receiver with Ctrl+C after checking the numbered recordings.
