#!/usr/bin/env python3
"""Zero-orphan Unix SEQPACKET bridge for ovestokke/pixel-weather (MIT License).

Streams 512x380 RGBA8 frames from the bundled static Rust engine into alternating
top-down BITMAPV4HEADER BMP files for crisp zero-copy loading in QtQuick Image.

Credits:
- ovestokke/pixel-weather (MIT): https://github.com/ovestokke/pixel-weather
- ovestokke/noctalia-plugins (MIT): https://github.com/ovestokke/noctalia-plugins
- Forecast data: MET Norway Locationforecast 2.0 (CC BY 4.0)
"""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import argparse
import array
import ctypes
import json
import mmap
import os
import select
import shutil
import signal
import socket
import struct
import subprocess
import tempfile
import time
from pathlib import Path

HELLO = struct.pack("<II", 1, 1)
REQUEST = FRAME = struct.pack("<II", 2, 0)
DISPLAY_W = 512
DISPLAY_H = 380
DISPLAY_BYTES = DISPLAY_W * DISPLAY_H * 4
PR_SET_PDEATHSIG = 1
DEFAULT_UA = "VeyraNordicWeather/1.0.0 (https://github.com/An-deomi/veyra-dotfiles)"

# 122-byte top-down 32-bit RGBA BITMAPV4HEADER matching Rust's RGBA8 memfd layout.
BMP_V4_HEADER = (
    struct.pack("<2sIHHI", b"BM", 122 + DISPLAY_BYTES, 0, 0, 122)
    + struct.pack("<IiiHHIIiiII", 108, DISPLAY_W, -DISPLAY_H, 1, 32, 3, DISPLAY_BYTES, 2835, 2835, 0, 0)
    + struct.pack("<IIII", 0x000000FF, 0x0000FF00, 0x00FF0000, 0xFF000000)
    + b"sRGB"
    + (b"\x00" * 48)
)

_stop = False


def _on_signal(_signum: int, _frame: object) -> None:
    global _stop
    _stop = True


def _set_pdeathsig_sigterm() -> None:
    try:
        libc = ctypes.CDLL("libc.so.6")
        libc.prctl(PR_SET_PDEATHSIG, signal.SIGTERM, 0, 0, 0)
    except OSError:
        pass


def _emit(payload: dict) -> None:
    try:
        sys.stdout.write(json.dumps(payload, separators=(",", ":")) + "\n")
        sys.stdout.flush()
    except BrokenPipeError:
        global _stop
        _stop = True


def _connect_and_map(sock_path: Path, proc: subprocess.Popen, timeout: float = 4.0) -> tuple[socket.socket, int, mmap.mmap]:
    client = socket.socket(socket.AF_UNIX, socket.SOCK_SEQPACKET)
    client.settimeout(3.0)
    deadline = time.monotonic() + timeout
    while not _stop:
        if proc.poll() is not None:
            client.close()
            raise RuntimeError(f"Rust engine exited early with code {proc.returncode}")
        try:
            client.connect(str(sock_path))
            break
        except (FileNotFoundError, ConnectionRefusedError):
            if time.monotonic() >= deadline:
                client.close()
                raise RuntimeError("Timed out waiting for Rust engine socket")
            time.sleep(0.01)
    if _stop:
        client.close()
        raise RuntimeError("Stopped before connecting")

    client.sendall(HELLO)
    int_size = array.array("i").itemsize
    packet, anc, flags, _ = client.recvmsg(17, socket.CMSG_SPACE(int_size), socket.MSG_CMSG_CLOEXEC)
    if flags & (socket.MSG_TRUNC | socket.MSG_CTRUNC):
        client.close()
        raise RuntimeError("Truncated HELLO reply from Rust engine")
    expected = struct.pack("<IIII", 1, 0, DISPLAY_W, DISPLAY_H)
    if packet != expected:
        client.close()
        raise RuntimeError(f"Unexpected HELLO reply: {packet!r}")

    rights = array.array("i")
    for level, kind, data in anc:
        if (level, kind) == (socket.SOL_SOCKET, socket.SCM_RIGHTS):
            rights.frombytes(data[: (len(data) // int_size) * int_size])
    if len(rights) != 1:
        client.close()
        raise RuntimeError("Expected exactly one memfd in HELLO reply")

    fd = rights[0]
    try:
        mapping = mmap.mmap(fd, DISPLAY_BYTES, access=mmap.ACCESS_READ)
    except Exception:
        os.close(fd)
        client.close()
        raise
    return client, fd, mapping


def _request_frame(client: socket.socket) -> None:
    client.sendall(REQUEST)
    packet, _anc, _flags, _ = client.recvmsg(9, socket.CMSG_SPACE(array.array("i").itemsize))
    if packet != FRAME:
        raise RuntimeError(f"Unexpected FRAME reply: {packet!r}")


def _write_hour_selection(sock_path: Path, value: str) -> None:
    hour_path = Path(f"{sock_path}.hour")
    tmp_path = Path(f"{sock_path}.hour.tmp")
    tmp_path.write_text(value, encoding="ascii")
    os.replace(tmp_path, hour_path)


def _runtime_base_dir() -> Path:
    xdg = os.environ.get("XDG_RUNTIME_DIR", "").strip()
    if xdg and os.path.isdir(xdg):
        return Path(xdg)
    return Path(tempfile.gettempdir())


def _cleanup_proc(proc: subprocess.Popen | None) -> None:
    if proc is None:
        return
    if proc.poll() is None:
        try:
            proc.terminate()
            proc.wait(timeout=1.5)
        except subprocess.TimeoutExpired:
            try:
                proc.kill()
                proc.wait(timeout=1.0)
            except OSError:
                pass
        except OSError:
            pass


def main(argv: list[str] | None = None) -> int:
    global _stop
    _set_pdeathsig_sigterm()
    signal.signal(signal.SIGTERM, _on_signal)
    signal.signal(signal.SIGINT, _on_signal)

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--binary", required=True)
    parser.add_argument("--motif", choices=["fjord", "bryggene", "tjern"], default="fjord")
    parser.add_argument("--lat", type=float, default=33.5138)
    parser.add_argument("--lon", type=float, default=36.2765)
    parser.add_argument("--place-label", default="Damascus")
    parser.add_argument("--temp-unit", choices=["c", "k"], default="c")
    parser.add_argument("--mode", choices=["met", "offline", "fixture"], default="met")
    parser.add_argument("--fps", type=float, default=6.0)
    parser.add_argument("--user-agent", default=DEFAULT_UA)
    args = parser.parse_args(argv)

    binary = Path(args.binary)
    if not binary.is_file() or not os.access(binary, os.X_OK):
        _emit({"type": "error", "message": f"Missing or non-executable engine: {binary}"})
        return 1

    interval = 1.0 / max(1.0, min(12.0, args.fps))
    run_dir = Path(tempfile.mkdtemp(prefix=f"veyra-nordic-{os.getpid()}-", dir=str(_runtime_base_dir())))
    os.chmod(run_dir, 0o700)
    sock_path = run_dir / "weather.sock"
    status_path = Path(f"{sock_path}.json")
    frame_paths = [run_dir / "f0.bmp", run_dir / "f1.bmp", run_dir / "f2.bmp"]
    frame_idx = 0
    last_status_bytes = b""

    label = args.place_label.strip() or f"{args.lat:.2f}, {args.lon:.2f}"
    cmd = [
        str(binary),
        str(sock_path),
        args.motif,
        "--lat", f"{args.lat:.4f}",
        "--lon", f"{args.lon:.4f}",
        "--status",
        "--hud-locale", "en",
        "--temp-unit", args.temp_unit,
        "--place-label", label,
    ]
    if args.mode == "met":
        cmd.extend(["--met-user-agent", args.user_agent])
    elif args.mode == "fixture":
        cmd.append("--fixture")
    else:
        cmd.append("--offline")

    proc: subprocess.Popen | None = None
    client: socket.socket | None = None
    mem_fd: int | None = None
    mapping: mmap.mmap | None = None

    stdin_fd = sys.stdin.fileno()
    stdin_buf = b""
    stdin_open = True

    def drain_stdin(timeout: float) -> bool:
        nonlocal stdin_buf, stdin_open
        if not stdin_open:
            if timeout > 0:
                time.sleep(timeout)
            return False
        ready_read, _, _ = select.select([stdin_fd], [], [], max(0.0, timeout))
        if not ready_read:
            return False
        try:
            chunk = os.read(stdin_fd, 4096)
        except OSError:
            chunk = b""
        if not chunk:
            stdin_open = False
            global _stop
            _stop = True
            return False
        stdin_buf += chunk
        wake_now = False
        while b"\n" in stdin_buf:
            raw_line, stdin_buf = stdin_buf.split(b"\n", 1)
            line = raw_line.decode("utf-8", errors="replace").strip()
            if not line:
                continue
            if line == "quit":
                _stop = True
                return False
            if line.startswith("hour "):
                val = line[5:].strip()
                if val == "now" or (val.isdigit() and len(val) <= 12):
                    try:
                        _write_hour_selection(sock_path, val)
                        wake_now = True
                    except OSError:
                        pass
        return wake_now

    try:
        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            preexec_fn=_set_pdeathsig_sigterm,
        )
        client, mem_fd, mapping = _connect_and_map(sock_path, proc)

        while not _stop:
            tick_start = time.monotonic()
            _request_frame(client)

            out_path = frame_paths[frame_idx]
            frame_idx = (frame_idx + 1) % len(frame_paths)
            tmp_bmp = run_dir / ".frame.bmp.tmp"
            with open(tmp_bmp, "wb") as handle:
                handle.write(BMP_V4_HEADER)
                handle.write(mapping)
            os.chmod(tmp_bmp, 0o600)
            os.replace(tmp_bmp, out_path)
            _emit({"type": "frame", "path": str(out_path)})

            if status_path.is_file():
                try:
                    raw_status = status_path.read_bytes()
                except OSError:
                    raw_status = b""
                if raw_status and raw_status != last_status_bytes:
                    last_status_bytes = raw_status
                    try:
                        parsed = json.loads(raw_status.decode("utf-8"))
                        if isinstance(parsed, dict):
                            _emit({"type": "status", "data": parsed})
                    except (ValueError, UnicodeDecodeError):
                        pass

            remaining = interval - (time.monotonic() - tick_start)
            while not _stop and remaining > 0:
                if drain_stdin(remaining):
                    break
                remaining = interval - (time.monotonic() - tick_start)
            if not _stop:
                drain_stdin(0.0)

        return 0
    except Exception as exc:
        if not _stop:
            _emit({"type": "error", "message": str(exc)})
            return 1
        return 0
    finally:
        if mapping is not None:
            try:
                mapping.close()
            except Exception:
                pass
        if mem_fd is not None:
            try:
                os.close(mem_fd)
            except OSError:
                pass
        if client is not None:
            try:
                client.close()
            except OSError:
                pass
        _cleanup_proc(proc)
        shutil.rmtree(run_dir, ignore_errors=True)


if __name__ == "__main__":
    raise SystemExit(main())
