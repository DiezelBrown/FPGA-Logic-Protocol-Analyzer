
import argparse

import matplotlib.pyplot as plt
import numpy as np

from measurements import analyze_channel
from uart_decoder import decode_uart
from spi_decoder import decode_spi
from i2c_decoder import decode_i2c


def plot_capture(filename, sample_rate, max_samples,
                 uart_channel=None, uart_baud=None,
                 spi_enabled=False, i2c_enabled=False,
                 spi_clk=0, spi_mosi=1, spi_miso=2, spi_cs=3,
                 i2c_scl=0, i2c_sda=1):

    if sample_rate <= 0:
        raise ValueError("Sample rate must be positive")

    if max_samples <= 0:
        raise ValueError("Maximum samples must be positive")

    data = np.fromfile(filename, dtype=np.uint8)

    if data.size == 0:
        raise ValueError("Capture file is empty")

    count = min(len(data), max_samples)
    data = data[:count]

    time_us = np.arange(count) / sample_rate * 1e6

    fig, ax = plt.subplots(figsize=(15, 9))

    # Display all eight digital channels.
    for channel in range(8):
        values = (data >> channel) & 1

        ax.step(
            time_us,
            values + channel * 2,
            where="post",
            linewidth=1.5,
            label=f"CH{channel}"
        )

    ax.set_yticks([channel * 2 + 0.5 for channel in range(8)])
    ax.set_yticklabels([f"CH{channel}" for channel in range(8)])
    ax.set_xlabel("Time (microseconds)")
    ax.set_title("FPGA Logic Analyzer - 8-Channel Capture")
    ax.grid(True, axis="x", alpha=0.3)
    ax.set_xlim(time_us[0], time_us[-1])
    ax.set_ylim(-0.5, 25)

    measurement_lines = []

    for channel in range(8):
        result = analyze_channel(data, channel, sample_rate)

        frequency = result["frequency_hz"]
        widths = result["high_widths_us"]

        freq_text = (
            f"{frequency / 1000:.2f} kHz"
            if frequency is not None else "N/A"
        )

        width_text = (
            f"{np.mean(widths):.2f} us"
            if widths else "N/A"
        )

        measurement_lines.append(
            f"CH{channel}: {freq_text} | HIGH: {width_text}"
        )

    fig.subplots_adjust(right=0.76)

    fig.text(
        0.78,
        0.85,
        "\n".join(measurement_lines),
        fontsize=9,
        family="monospace",
        verticalalignment="top"
    )

    # UART decoding.
    if uart_channel is not None and uart_baud is not None:

        decoded = decode_uart(
            data,
            channel=uart_channel,
            sample_rate=sample_rate,
            baud_rate=uart_baud
        )

        ax.axhline(16, color="gray", alpha=0.3)

        for item in decoded:
            time = item["time_us"]
            value = item["value"]

            ax.axvline(
                time,
                linestyle=":",
                color="red",
                alpha=0.4
            )

            ax.text(
                time,
                18,
                f"0x{value:02X}",
                rotation=90,
                fontsize=9,
                color="red",
                verticalalignment="center"
            )

        print(f"Decoded {len(decoded)} UART bytes")

        for item in decoded:
            print(
                f"Time: {item['time_us']:.2f} us | "
                f"Byte: 0x{item['value']:02X}"
            )

    # SPI Mode 0 decoding.
    if spi_enabled:

        decoded_spi = decode_spi(
            data,
            clk_channel=spi_clk,
            mosi_channel=spi_mosi,
            miso_channel=spi_miso,
            cs_channel=spi_cs
        )

        ax.axhline(19, color="gray", alpha=0.3)

        for item in decoded_spi:
            time = item["sample"] / sample_rate * 1e6

            ax.axvline(
                time,
                color="purple",
                linestyle="--",
                alpha=0.4
            )

            ax.text(
                time,
                21,
                f"MOSI: 0x{item['mosi']:02X}\n"
                f"MISO: 0x{item['miso']:02X}",
                rotation=90,
                fontsize=8,
                color="purple",
                verticalalignment="center"
            )

        print(f"\nDecoded {len(decoded_spi)} SPI bytes")

        for item in decoded_spi:
            print(
                f"Time: {item['sample'] / sample_rate * 1e6:.2f} us | "
                f"MOSI: 0x{item['mosi']:02X} | "
                f"MISO: 0x{item['miso']:02X}"
            )

    # I2C decoding.
    if i2c_enabled:

        decoded_i2c = decode_i2c(
            data,
            scl_channel=i2c_scl,
            sda_channel=i2c_sda
        )

        ax.axhline(22, color="gray", alpha=0.3)

        print(f"\nDecoded {len(decoded_i2c)} I2C events")

        for item in decoded_i2c:
            time = item["sample"] / sample_rate * 1e6

            if item["type"] == "ADDRESS":
                direction = "READ" if item["read"] else "WRITE"
                ack = "ACK" if item["ack"] else "NACK"
                label = f"ADDR: 0x{item['address']:02X} {direction} {ack}"

            elif item["type"] == "DATA":
                ack = "ACK" if item["ack"] else "NACK"
                label = f"DATA: 0x{item['value']:02X} {ack}"

            else:
                label = item["type"]

            ax.axvline(
                time,
                color="darkgreen",
                linestyle="--",
                alpha=0.4
            )

            ax.text(
                time,
                23.5,
                label,
                rotation=90,
                fontsize=8,
                color="darkgreen",
                verticalalignment="center"
            )

            print(f"Time: {time:.2f} us | {label}")

    plt.show()


if __name__ == "__main__":

    parser = argparse.ArgumentParser()

    parser.add_argument("file", help="Binary capture file")

    parser.add_argument(
        "--rate", type=float, default=1_000_000,
        help="Sampling rate in samples/second"
    )

    parser.add_argument(
        "--samples", type=int, default=1000,
        help="Maximum samples to display"
    )

    parser.add_argument(
        "--uart-channel", type=int, choices=range(8)
    )

    parser.add_argument("--uart-baud", type=int)

    parser.add_argument("--spi", action="store_true")

    parser.add_argument(
        "--spi-clk", type=int, choices=range(8), default=0
    )

    parser.add_argument(
        "--spi-mosi", type=int, choices=range(8), default=1
    )

    parser.add_argument(
        "--spi-miso", type=int, choices=range(8), default=2
    )

    parser.add_argument(
        "--spi-cs", type=int, choices=range(8), default=3
    )

    parser.add_argument("--i2c", action="store_true")

    parser.add_argument(
        "--i2c-scl", type=int, choices=range(8), default=0
    )

    parser.add_argument(
        "--i2c-sda", type=int, choices=range(8), default=1
    )

    args = parser.parse_args()

    if (args.uart_channel is None) != (args.uart_baud is None):
        parser.error(
            "--uart-channel and --uart-baud must be provided together"
        )

    plot_capture(
        filename=args.file,
        sample_rate=args.rate,
        max_samples=args.samples,
        uart_channel=args.uart_channel,
        uart_baud=args.uart_baud,
        spi_enabled=args.spi,
        i2c_enabled=args.i2c,
        spi_clk=args.spi_clk,
        spi_mosi=args.spi_mosi,
        spi_miso=args.spi_miso,
        spi_cs=args.spi_cs,
        i2c_scl=args.i2c_scl,
        i2c_sda=args.i2c_sda
    )
