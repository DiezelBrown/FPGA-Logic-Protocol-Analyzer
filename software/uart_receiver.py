
import argparse
import time
from pathlib import Path

import serial

SAMPLE_COUNT = 131_072
BAUD_RATE = 3_000_000


def receive_capture(port, output_file, baud=BAUD_RATE,
                    continuous=False):

    output = Path(output_file)
    output.parent.mkdir(parents=True, exist_ok=True)

    print(f"Connecting to {port} at {baud} baud...")

    with serial.Serial(port, baud, timeout=5) as ser:
        ser.reset_input_buffer()

        capture_number = 1

        try:
            while True:
                print(f"Waiting for {SAMPLE_COUNT} samples...")

                samples = bytearray()
                start_time = None

                while len(samples) < SAMPLE_COUNT:
                    remaining = SAMPLE_COUNT - len(samples)

                    if not samples:
                        chunk = ser.read(1)
                    else:
                        chunk = ser.read(min(remaining, 4096))

                    if not chunk:
                        if continuous and not samples:
                            continue

                        raise TimeoutError(
                            f"Timed out after receiving "
                            f"{len(samples)} samples"
                        )

                    if start_time is None:
                        start_time = time.perf_counter()

                    samples.extend(chunk)

                elapsed = time.perf_counter() - start_time

                if continuous:
                    filename = output.with_name(
                        f"{output.stem}_{capture_number:04d}"
                        f"{output.suffix}"
                    )
                else:
                    filename = output

                filename.write_bytes(samples)

                print(f"Received {len(samples)} samples")
                print(f"Transfer time: {elapsed:.3f} seconds")
                print(f"Saved capture to {filename}")

                capture_number += 1

                if not continuous:
                    break

        except KeyboardInterrupt:
            print("\nReceiver stopped.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Receive FPGA logic analyzer samples"
    )

    parser.add_argument("--port", required=True)

    parser.add_argument(
        "--output",
        default="software/capture.bin"
    )

    parser.add_argument(
        "--baud",
        type=int,
        default=BAUD_RATE
    )

    parser.add_argument(
        "--continuous",
        action="store_true"
    )

    args = parser.parse_args()

    receive_capture(
        args.port,
        args.output,
        args.baud,
        args.continuous
    )
