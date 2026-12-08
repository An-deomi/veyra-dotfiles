#!/usr/bin/env python3
"""Compile the Veyra GTK 4 / Libadwaita live-CSS GIO module on demand."""
from __future__ import annotations

import os
import shlex
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True

DEFAULT_MODULE_DIR = Path.home() / ".local" / "lib" / "veyra-gio-modules"
MODULE_FILENAME = "libgioveyracss.so"
SOURCE_PATH = Path(__file__).resolve().with_name("gioveyracss.c")


def ensure_built(output_dir: Path | None = None) -> Path | None:
    """Ensure libgioveyracss.so is compiled and up to date in output_dir."""
    target_dir = Path(output_dir) if output_dir is not None else DEFAULT_MODULE_DIR
    target_dir.mkdir(parents=True, exist_ok=True)
    target = target_dir / MODULE_FILENAME

    # GIO skips eager loading if a stale giomodule.cache omits empty-query modules.
    cache_file = target_dir / "giomodule.cache"
    if cache_file.exists():
        try:
            cache_file.unlink()
        except OSError:
            pass

    if not SOURCE_PATH.is_file():
        return target if target.is_file() else None

    if target.is_file() and target.stat().st_mtime >= SOURCE_PATH.stat().st_mtime:
        return target

    gcc = shutil.which("gcc")
    pkg_config = shutil.which("pkg-config")
    if not gcc or not pkg_config:
        return target if target.is_file() else None

    cflags_res = subprocess.run(
        [pkg_config, "--cflags", "--libs", "gio-2.0"],
        capture_output=True,
        text=True,
        check=False,
        timeout=10,
    )
    if cflags_res.returncode != 0:
        raise RuntimeError(
            f"pkg-config gio-2.0 failed: {(cflags_res.stderr or cflags_res.stdout).strip()}"
        )
    gio_flags = shlex.split(cflags_res.stdout)

    fd, tmp_name = tempfile.mkstemp(prefix=".libgioveyracss-", suffix=".so", dir=str(target_dir))
    os.close(fd)
    try:
        cmd = [
            gcc,
            "-shared",
            "-fPIC",
            "-O2",
            "-Wall",
            "-Wextra",
            str(SOURCE_PATH),
            "-o",
            tmp_name,
            *gio_flags,
            "-ldl",
        ]
        res = subprocess.run(cmd, capture_output=True, text=True, check=False, timeout=20)
        if res.returncode != 0:
            raise RuntimeError(
                f"Failed to compile {SOURCE_PATH.name}: {(res.stderr or res.stdout).strip()}"
            )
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


if __name__ == "__main__":
    built = ensure_built()
    if built is None:
        print("Skipped building GIO GTK4 live-reload module (compiler or source unavailable).")
        raise SystemExit(1)
    print(f"Built GTK4 live-reload GIO module: {built}")
