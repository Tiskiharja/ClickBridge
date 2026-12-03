#!/usr/bin/env python3
"""Exercise the synthetic ClickBridge diagnostic over a local TCP socket."""

from pathlib import Path
import queue
import socket
import subprocess
import sys
import threading
import time


def expect_frame(peer, expected):
    frame = bytearray()
    while len(frame) < len(expected):
        chunk = peer.recv(len(expected) - len(frame))
        if not chunk:
            raise AssertionError(f"Peer closed before sending {expected.hex()}")
        frame.extend(chunk)
    if frame != expected:
        raise AssertionError(f"Expected {expected.hex()}, received {frame.hex()}")


def run(binary):
    process = subprocess.Popen(
        [str(binary), "--openbikecontrol", "--loopback"],
        stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        text=True,
    )
    lines = queue.Queue()

    def collect_output():
        for line in process.stdout:
            lines.put(line.rstrip())
        lines.put(None)

    threading.Thread(target=collect_output, daemon=True).start()

    def expect_output(prefix):
        deadline = time.monotonic() + 5
        observed = []
        while time.monotonic() < deadline:
            try:
                line = lines.get(timeout=max(0, deadline - time.monotonic()))
            except queue.Empty:
                break
            if line is None:
                break
            if line.startswith(prefix):
                return line
            observed.append(line)
        raise AssertionError(f"Expected {prefix!r}. Diagnostic output was {observed!r}")

    def command(text):
        process.stdin.write(text + "\n")
        process.stdin.flush()

    def connect(port):
        return socket.create_connection(("127.0.0.1", port), timeout=5)

    try:
        listening = expect_output("OpenBikeControl: listening on port ")
        port = int(listening.split()[-1])
        command("up")
        expect_output("No connected app accepts this shift.")
        with connect(port) as first:
            expect_frame(first, b"\x02\xff\x01")
            expect_output("OpenBikeControl: 1 connected")

            # Reproduce zeros before and after app-info and verify later haptic and shift traffic.
            first.sendall(b"\x00")
            first.sendall(b"\x04\x01")
            first.sendall(b"\x04mock\x00\x01\x01\x00\x03\x01\x00\x00")
            expect_output("OpenBikeControl: app capabilities received")
            first.sendall(b"\x00")
            command("down")
            expect_output("No connected app accepts this shift.")
            command("up")
            expect_frame(first, b"\x01\x01\x01")
            expect_frame(first, b"\x01\x01\x00")

            # A device-to-app message in the opposite direction closes this connection.
            first.sendall(b"\x02\xff\x01")
            expect_output("OpenBikeControl: invalid incoming message (unexpected type 0x02 at stream offset 17)")
            if first.recv(1):
                raise AssertionError("Malformed input did not close the client")
            expect_output("OpenBikeControl: 0 connected")

        with connect(port) as second:
            expect_frame(second, b"\x02\xff\x01")
            expect_output("OpenBikeControl: 1 connected")
            command("down")
            expect_frame(second, b"\x01\x02\x01")
            expect_frame(second, b"\x01\x02\x00")
        expect_output("OpenBikeControl: 0 connected")
        command("quit")
        if process.wait(timeout=5) != 0:
            raise AssertionError(f"Diagnostic exited with status {process.returncode}")
    finally:
        if process.poll() is None:
            process.terminate()
            try:
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


if __name__ == "__main__":
    binary = Path(sys.argv[1] if len(sys.argv) > 1 else ".build/debug/clickbridge-diagnostic")
    run(binary.resolve())
    print("OpenBikeControl TCP smoke test passed")
