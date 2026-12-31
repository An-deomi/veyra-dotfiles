#!/usr/bin/env python3
"""Compile the lightweight zero-dependency C telemetry helper (veyra-sysmon).

Installs to ~/.local/bin/veyra-sysmon (or a custom directory) using gcc.
Silently skips if gcc is unavailable; Quickshell falls back to Python scripts.
"""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True

DEFAULT_BIN_DIR = Path.home() / ".local" / "bin"
BIN_FILENAME = "veyra-sysmon"
SOURCE_PATH = Path(__file__).resolve().with_name("veyra_sysmon.c")


def ensure_built(output_dir: Path | None = None, force: bool = False) -> Path | None:
    """Ensure veyra-sysmon is compiled and up to date in output_dir."""
    if not SOURCE_PATH.is_file():
        return None

    target_dir = Path(output_dir) if output_dir is not None else DEFAULT_BIN_DIR
    target = target_dir / BIN_FILENAME

    if not force and target.is_file() and target.stat().st_mtime >= SOURCE_PATH.stat().st_mtime:
        return target

    gcc = shutil.which("gcc") or shutil.which("cc")
    if not gcc:
        return target if target.is_file() else None

    target_dir.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=".veyra-sysmon-", dir=str(target_dir))
    os.close(fd)
    try:
        res = subprocess.run(
            [gcc, "-O2", "-Wall", "-Wextra", "-o", tmp_name, str(SOURCE_PATH)],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        if res.returncode != 0:
            if res.stderr:
                sys.stderr.write(res.stderr)
            return target if target.is_file() else None
        os.chmod(tmp_name, 0o755)
        os.replace(tmp_name, target)
        return target
    except (OSError, subprocess.SubprocessError):
        return target if target.is_file() else None
    finally:
        if os.path.exists(tmp_name):
            try:
                os.unlink(tmp_name)
            except OSError:
                pass


def main() -> int:
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else None
    built = ensure_built(output_dir=out_dir)
    if built is None:
        return 1
    print(built)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
