"""Small safe file-writing helpers for generated theme integrations."""
from __future__ import annotations

import sys
from pathlib import Path

_THEME_ROOT = str(Path(__file__).resolve().parents[1])
if _THEME_ROOT not in sys.path:
    sys.path.insert(0, _THEME_ROOT)

from core.io_utils import atomic_write_text as _core_atomic_write_text


def atomic_write_text(path: Path | str, content: str) -> None:
    """Replace a config file atomically while preserving its permission bits.

    Symlinks are rejected rather than silently replaced: these appliers should
    not change the meaning of a user's linked configuration file.
    """
    _core_atomic_write_text(
        path,
        content,
        durable=True,
        reject_symlink=True,
        skip_if_unchanged=False,
        fsync_dir=True,
    )
