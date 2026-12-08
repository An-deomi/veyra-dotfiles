"""Shared atomic I/O, JSON, and hashing helpers for Veyra theme scripts."""
from __future__ import annotations

import hashlib
import json
import os
import stat
import tempfile
from pathlib import Path
from typing import Any


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def read_json_dict(path: Path | str) -> dict[str, Any]:
    try:
        raw = json.loads(Path(path).read_text(encoding="utf-8"))
        return raw if isinstance(raw, dict) else {}
    except (OSError, UnicodeError, ValueError):
        return {}


def atomic_write_bytes(
    path: Path | str,
    data: bytes,
    *,
    mode: int | None = None,
    durable: bool = True,
    reject_symlink: bool = False,
    skip_if_unchanged: bool = True,
    fsync_dir: bool = False,
) -> bool:
    """Atomically write bytes to *path*. Returns True if the file was rewritten."""
    target = Path(path).expanduser()
    if reject_symlink and target.is_symlink():
        raise ValueError(f"refusing to replace symlinked config file: {target}")

    if skip_if_unchanged:
        try:
            if target.is_file() and not target.is_symlink() and target.read_bytes() == data:
                return False
        except OSError:
            pass

    target.parent.mkdir(parents=True, exist_ok=True)
    if mode is None:
        try:
            mode = stat.S_IMODE(target.stat().st_mode)
        except FileNotFoundError:
            mode = 0o600

    fd, tmp_name = tempfile.mkstemp(prefix=f".{target.name}.", suffix=".tmp", dir=str(target.parent))
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            if durable:
                os.fsync(stream.fileno())
        os.chmod(tmp_name, mode)
        os.replace(tmp_name, target)
        if fsync_dir:
            try:
                dir_fd = os.open(target.parent, os.O_RDONLY | getattr(os, "O_DIRECTORY", 0))
                try:
                    os.fsync(dir_fd)
                finally:
                    os.close(dir_fd)
            except OSError:
                pass
        return True
    except BaseException:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def atomic_write_text(
    path: Path | str,
    text: str,
    *,
    mode: int | None = None,
    durable: bool = True,
    reject_symlink: bool = False,
    skip_if_unchanged: bool = True,
    fsync_dir: bool = False,
) -> bool:
    return atomic_write_bytes(
        path,
        text.encode("utf-8"),
        mode=mode,
        durable=durable,
        reject_symlink=reject_symlink,
        skip_if_unchanged=skip_if_unchanged,
        fsync_dir=fsync_dir,
    )


def atomic_write_json(
    path: Path | str,
    data: Any,
    *,
    indent: int | None = 2,
    mode: int | None = None,
    durable: bool = True,
) -> bool:
    if indent is None:
        rendered = json.dumps(data, separators=(",", ":"), ensure_ascii=False)
    else:
        rendered = json.dumps(data, indent=indent, ensure_ascii=False) + "\n"
    return atomic_write_text(path, rendered, mode=mode, durable=durable, skip_if_unchanged=True)
