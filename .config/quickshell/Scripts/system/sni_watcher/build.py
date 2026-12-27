#!/usr/bin/env python3
"""Compile the Veyra lightweight sd-bus StatusNotifierWatcher daemon on demand."""
from __future__ import annotations

import argparse
import os
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True

DEFAULT_BIN_DIR = Path.home() / ".local" / "bin"
BIN_FILENAME = "veyra-sni-watcher"
SOURCE_PATH = Path(__file__).resolve().with_name("veyra_sni_watcher.c")


def ensure_built(output_dir: Path | None = None) -> Path | None:
    """Ensure veyra-sni-watcher is compiled and up to date in output_dir."""
    target_dir = Path(output_dir) if output_dir is not None else DEFAULT_BIN_DIR
    target_dir.mkdir(parents=True, exist_ok=True)
    target = target_dir / BIN_FILENAME

    if not SOURCE_PATH.is_file():
        return target if target.is_file() else None

    if target.is_file() and target.stat().st_mtime >= SOURCE_PATH.stat().st_mtime:
        return target

    gcc = shutil.which("gcc")
    pkg_config = shutil.which("pkg-config")
    if not gcc or not pkg_config:
        return target if target.is_file() else None

    cflags_res = subprocess.run(
        [pkg_config, "--cflags", "--libs", "libsystemd"],
        capture_output=True,
        text=True,
        check=False,
        timeout=10,
    )
    if cflags_res.returncode != 0:
        raise RuntimeError(
            f"pkg-config libsystemd failed: {(cflags_res.stderr or cflags_res.stdout).strip()}"
        )
    systemd_flags = shlex.split(cflags_res.stdout)

    fd, tmp_name = tempfile.mkstemp(prefix=".veyra-sni-watcher-", dir=str(target_dir))
    os.close(fd)
    try:
        cmd = [
            gcc,
            "-O2",
            "-Wall",
            "-Wextra",
            "-s",
            str(SOURCE_PATH),
            "-o",
            tmp_name,
            *systemd_flags,
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False, timeout=20)
        if res.returncode != 0:
            raise RuntimeError(
                f"Failed to compile {SOURCE_PATH.name}: {(res.stderr or res.stdout).strip()}"
            )
        if res.stderr.strip():
            sys.stderr.write(res.stderr)
        os.chmod(tmp_name, 0o755)
        os.replace(tmp_name, target)
    except BaseException:
        try:
            if os.path.exists(tmp_name):
                os.unlink(tmp_name)
        except OSError:
            pass
        raise
    return target


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build veyra-sni-watcher on demand.")
    parser.add_argument(
        "--print-path",
        action="store_true",
        help="Print only the built binary path to stdout.",
    )
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=None,
        help="Override output directory (defaults to ~/.local/bin).",
    )
    args = parser.parse_args(argv)

    built = ensure_built(args.output_dir)
    if built is None:
        if not args.print_path:
            print("Skipped building veyra-sni-watcher (compiler or source unavailable).")
        return 1
    if args.print_path:
        print(built)
    else:
        print(f"Built StatusNotifierWatcher daemon: {built}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
