#!/usr/bin/env python3
"""Fetch and cache timestamped LRC synced lyrics from LRCLIB.

Stdlib-only. Never raises on offline/network errors — returns empty payload cleanly.
Usage:
  fetch_lyrics.py <artist> <title>
"""
from __future__ import annotations

import hashlib
import json
import os
import re
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

sys.dont_write_bytecode = True

LRC_TAG_RE = re.compile(r"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]")


def _cache_dir() -> Path:
    raw = os.environ.get("XDG_CACHE_HOME", "").strip()
    base = Path(raw) if raw else Path(os.environ.get("HOME", str(Path.home()))) / ".cache"
    return base / "veyra" / "lyrics"


def cache_key(artist: str, title: str) -> str:
    norm = f"{artist.strip().lower()}||{title.strip().lower()}"
    return hashlib.sha256(norm.encode("utf-8")).hexdigest()


def parse_lrc(lrc_text: str) -> list[dict]:
    lines: list[dict] = []
    if not lrc_text:
        return lines
    for raw_line in lrc_text.splitlines():
        tags = list(LRC_TAG_RE.finditer(raw_line))
        if not tags:
            continue
        lyric = LRC_TAG_RE.sub("", raw_line).strip()
        if not lyric:
            continue
        for m in tags:
            mins = int(m.group(1))
            secs = int(m.group(2))
            frac = m.group(3) or "0"
            if len(frac) == 1:
                ms_frac = int(frac) * 100
            elif len(frac) == 2:
                ms_frac = int(frac) * 10
            else:
                ms_frac = int(frac[:3])
            ms = (mins * 60 + secs) * 1000 + ms_frac
            lines.append({"ms": ms, "text": lyric})
    lines.sort(key=lambda item: item["ms"])
    return lines


def _read_cache(path: Path) -> dict | None:
    if not path.is_file():
        return None
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, dict) and isinstance(data.get("lines"), list):
            return data
    except (OSError, ValueError):
        pass
    return None


def _write_cache(path: Path, payload: dict) -> None:
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        fd, tmp_name = tempfile.mkstemp(prefix=".lyrics-", suffix=".tmp", dir=path.parent)
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as fh:
                json.dump(payload, fh, ensure_ascii=False)
                fh.flush()
                os.fsync(fh.fileno())
            os.replace(tmp_name, path)
        finally:
            try:
                os.unlink(tmp_name)
            except FileNotFoundError:
                pass
    except OSError:
        pass


def fetch_lyrics(artist: str, title: str, timeout: float = 4.0) -> dict:
    clean_artist = (artist or "").strip()
    clean_title = (title or "").strip()
    if not clean_title:
        return {"synced": False, "lines": []}

    cpath = _cache_dir() / f"{cache_key(clean_artist, clean_title)}.json"
    cached = _read_cache(cpath)
    if cached is not None:
        return cached

    params = urllib.parse.urlencode({"artist_name": clean_artist, "track_name": clean_title})
    url = f"https://lrclib.net/api/get?{params}"
    req = urllib.request.Request(url, headers={"User-Agent": "VeyraShell/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            if resp.status != 200:
                return {"synced": False, "lines": []}
            data = json.loads(resp.read().decode("utf-8", errors="ignore"))
    except (urllib.error.URLError, TimeoutError, OSError, ValueError):
        return {"synced": False, "lines": []}

    synced_raw = data.get("syncedLyrics") if isinstance(data, dict) else ""
    parsed = parse_lrc(str(synced_raw or ""))
    result = {"synced": bool(parsed), "lines": parsed}
    _write_cache(cpath, result)
    return result


def main(argv: list[str]) -> int:
    artist = argv[0] if len(argv) >= 1 else ""
    title = argv[1] if len(argv) >= 2 else ""
    print(json.dumps(fetch_lyrics(artist, title), ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
