"""Thread-safe structured status report for Veyra theme apply runs."""
from __future__ import annotations

import threading
import time
from pathlib import Path
from typing import Any

from xdg_paths import state_home
from .io_utils import atomic_write_json


def status_report_path(home: str | Path | None = None) -> Path:
    return state_home(home) / "veyra" / "theme_apply_status.json"


class StatusReport:
    """Collects per-integration outcomes during an apply_theme run."""

    def __init__(self, home: str | Path | None = None) -> None:
        self.home = home
        self._lock = threading.Lock()
        self._started = time.perf_counter()
        self._entries: dict[str, dict[str, Any]] = {}
        self._meta: dict[str, Any] = {}

    def set_meta(self, **kwargs: Any) -> None:
        with self._lock:
            self._meta.update(kwargs)

    def record(
        self,
        category: str,
        name: str,
        status: str,
        detail: str = "",
        duration_ms: float | None = None,
    ) -> None:
        key = f"{category}:{name}"
        entry: dict[str, Any] = {
            "category": category,
            "name": name,
            "status": status,
            "detail": detail,
        }
        if duration_ms is not None:
            entry["durationMs"] = round(duration_ms, 1)
        with self._lock:
            self._entries[key] = entry

    def to_dict(self) -> dict[str, Any]:
        with self._lock:
            items = list(self._entries.values())
            meta = dict(self._meta)
        counts = {"ok": 0, "unchanged": 0, "skipped": 0, "failed": 0}
        for item in items:
            st = item.get("status", "ok")
            if st in counts:
                counts[st] += 1
        return {
            "version": 1,
            "updatedAt": int(time.time()),
            "totalDurationMs": round((time.perf_counter() - self._started) * 1000.0, 1),
            "summary": counts,
            "meta": meta,
            "items": items,
        }

    def save(self) -> Path | None:
        path = status_report_path(self.home)
        try:
            atomic_write_json(path, self.to_dict(), indent=2, durable=False)
            return path
        except OSError:
            return None
