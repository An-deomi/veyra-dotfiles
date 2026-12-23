#!/usr/bin/env python3
"""Discover installed Steam/Heroic/Cemu games, detect active arena game, and log sessions.

Stdlib-only. Subcommands:
  list
  detect-active [window_class] [window_title]
  log-session <game_name> <seconds>
"""
from __future__ import annotations

import datetime as dt
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

sys.dont_write_bytecode = True

SKIP_STEAM_PATTERNS = (
    "proton ",
    "proton-",
    "steam linux runtime",
    "steamworks common redistributables",
    "steam controller",
    "ubisoft connect",
)

ACF_KV_RE = re.compile(r'"([^"]+)"\s+"((?:[^"\\]|\\.)*)"')


def _home() -> Path:
    return Path(os.environ.get("HOME", str(Path.home())))


def _data_home() -> Path:
    raw = os.environ.get("XDG_DATA_HOME", "").strip()
    return Path(raw) if raw else _home() / ".local" / "share"


def _config_home() -> Path:
    raw = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(raw) if raw else _home() / ".config"


def _state_home() -> Path:
    raw = os.environ.get("XDG_STATE_HOME", "").strip()
    return Path(raw) if raw else _home() / ".local" / "state"


def _parse_acf(text: str) -> dict[str, str]:
    data: dict[str, str] = {}
    for m in ACF_KV_RE.finditer(text):
        key = m.group(1).strip().lower()
        val = m.group(2).replace(r"\\", "\\").replace(r'\"', '"').strip()
        if key not in data:
            data[key] = val
    return data


def _is_skipped_steam_name(name: str) -> bool:
    low = name.strip().lower()
    return not low or any(pat in low for pat in SKIP_STEAM_PATTERNS)


def _find_steam_cover(steam_root: Path, appid: str) -> str:
    cache = steam_root / "appcache" / "librarycache"
    candidates = [
        cache / f"{appid}_library_600x900.jpg",
        cache / appid / "library_600x900.jpg",
        cache / f"{appid}_library_hero.jpg",
        cache / appid / "library_hero.jpg",
        cache / f"{appid}_header.jpg",
        cache / appid / "header.jpg",
    ]
    for path in candidates:
        if path.is_file():
            return f"file://{path}"
    return ""


def scan_steam(steam_root: Path | None = None) -> list[dict]:
    root = steam_root if steam_root is not None else _data_home() / "Steam"
    steamapps = root / "steamapps"
    if not steamapps.is_dir():
        return []
    games: list[dict] = []
    for acf in sorted(steamapps.glob("appmanifest_*.acf")):
        try:
            data = _parse_acf(acf.read_text(encoding="utf-8", errors="ignore"))
        except OSError:
            continue
        appid = data.get("appid", "")
        name = data.get("name", "")
        if not appid.isdigit() or _is_skipped_steam_name(name):
            continue
        games.append({
            "id": f"steam:{appid}",
            "appid": appid,
            "name": name,
            "source": "STEAM",
            "cover": _find_steam_cover(root, appid),
            "launchCmd": ["steam", f"steam://rungameid/{appid}"],
        })
    return games


def scan_heroic(heroic_dir: Path | None = None) -> list[dict]:
    root = heroic_dir if heroic_dir is not None else _config_home() / "heroic"
    if not root.is_dir():
        return []
    games: list[dict] = []
    seen: set[str] = set()

    def _add(app_name: str, title: str, runner: str, cover: str) -> None:
        if not app_name or not title:
            return
        key = f"heroic:{runner}:{app_name}"
        if key in seen:
            return
        seen.add(key)
        games.append({
            "id": key,
            "name": title,
            "source": "HEROIC",
            "cover": cover if isinstance(cover, str) else "",
            "launchCmd": ["xdg-open", f"heroic://launch/{runner}/{app_name}"],
        })

    sideload = root / "sideload_apps" / "library.json"
    if sideload.is_file():
        try:
            payload = json.loads(sideload.read_text(encoding="utf-8"))
            entries = payload.get("games", []) if isinstance(payload, dict) else []
            for entry in entries:
                if not isinstance(entry, dict) or not entry.get("is_installed", True):
                    continue
                _add(
                    str(entry.get("app_name", "")).strip(),
                    str(entry.get("title", "")).strip(),
                    str(entry.get("runner", "sideload") or "sideload").strip(),
                    str(entry.get("art_cover") or entry.get("art_square") or "").strip(),
                )
        except (OSError, ValueError):
            pass

    legendary = root / "legendaryConfig" / "legendary" / "installed.json"
    if legendary.is_file():
        try:
            payload = json.loads(legendary.read_text(encoding="utf-8"))
            if isinstance(payload, dict):
                for app_name, entry in payload.items():
                    if not isinstance(entry, dict):
                        continue
                    _add(
                        str(app_name).strip(),
                        str(entry.get("title") or app_name).strip(),
                        "legendary",
                        "",
                    )
        except (OSError, ValueError):
            pass

    gog = root / "gog_store" / "installed.json"
    if gog.is_file():
        try:
            payload = json.loads(gog.read_text(encoding="utf-8"))
            entries = payload.get("installed", []) if isinstance(payload, dict) else []
            for entry in entries:
                if not isinstance(entry, dict):
                    continue
                app_name = str(entry.get("appName") or "").strip()
                _add(app_name, str(entry.get("title") or app_name).strip(), "gog", "")
        except (OSError, ValueError):
            pass

    return games


def scan_cemu(cemu_dir: Path | None = None) -> list[dict]:
    root = cemu_dir if cemu_dir is not None else _data_home() / "Cemu"
    cache_xml = root / "title_list_cache.xml"
    if not cache_xml.is_file():
        return []
    try:
        tree = ET.parse(cache_xml)
    except (OSError, ET.ParseError):
        return []

    by_group: dict[str, tuple[int, dict]] = {}
    for elem in tree.getroot().findall("title"):
        title_id = (elem.attrib.get("titleId") or "").strip().lower()
        group_id = (elem.attrib.get("group_id") or title_id).strip().lower()
        name = (elem.findtext("name") or "").strip()
        path = (elem.findtext("path") or "").strip()
        if not name:
            continue
        # Prefer base game titles (00050000*) over update (0005000e*) or DLC (0005000c*).
        if title_id.startswith("00050000"):
            priority = 0
        elif title_id.startswith("0005000e"):
            priority = 2
        elif title_id.startswith("0005000c"):
            priority = 3
        else:
            priority = 1
        cmd = ["cemu", "-g", path] if path else ["cemu"]
        record = {
            "id": f"cemu:{title_id or group_id}",
            "name": name,
            "source": "CEMU",
            "cover": "",
            "launchCmd": cmd,
        }
        dedup_key = group_id or name.lower()
        existing = by_group.get(dedup_key)
        if existing is None or priority < existing[0]:
            by_group[dedup_key] = (priority, record)
    return [pair[1] for pair in by_group.values()]


def list_games(
    steam_root: Path | None = None,
    heroic_dir: Path | None = None,
    cemu_dir: Path | None = None,
) -> list[dict]:
    items = scan_steam(steam_root) + scan_heroic(heroic_dir) + scan_cemu(cemu_dir)
    # Remove internal appid helper key for clean API output and deduplicate by lower name + source
    cleaned: list[dict] = []
    seen: set[tuple[str, str]] = set()
    for item in items:
        key = (item["source"], item["name"].lower())
        if key in seen:
            continue
        seen.add(key)
        cleaned.append({
            "id": item["id"],
            "name": item["name"],
            "source": item["source"],
            "cover": item["cover"],
            "launchCmd": item["launchCmd"],
        })
    cleaned.sort(key=lambda g: g["name"].lower())
    return cleaned


def _steam_name_map(steam_root: Path | None = None) -> dict[str, str]:
    mapping: dict[str, str] = {}
    for g in scan_steam(steam_root):
        appid = g.get("appid")
        if appid:
            mapping[appid] = g["name"]
    return mapping


def _clean_cemu_title(title: str) -> str:
    # Cemu window titles look like: "Cemu 2.x - Title [US] [00050000...]"
    m = re.search(r"cemu[^-]*-\s*(.+)", title, re.IGNORECASE)
    cleaned = m.group(1) if m else title
    cleaned = re.sub(r"\s*\[[^\]]*\]", "", cleaned).strip()
    cleaned = re.sub(r"\s*-\s*FPS:.*$", "", cleaned, flags=re.IGNORECASE).strip()
    return cleaned


def detect_active_game(
    win_class: str = "",
    win_title: str = "",
    steam_root: Path | None = None,
) -> str:
    cls = (win_class or "").strip()
    title = (win_title or "").strip()

    if not cls and not title:
        try:
            res = subprocess.run(
                ["hyprctl", "clients", "-j"],
                capture_output=True,
                text=True,
                timeout=3,
            )
            if res.returncode == 0:
                clients = json.loads(res.stdout or "[]")
                gaming = [
                    c for c in clients
                    if isinstance(c, dict)
                    and str((c.get("workspace") or {}).get("name", "")).strip() == "gaming"
                ]
                target = None
                for c in gaming:
                    c_cls = str(c.get("class") or "").lower()
                    if c_cls.startswith("steam_app_") or "cemu" in c_cls or "heroic" in c_cls:
                        target = c
                        break
                if target is None and gaming:
                    target = gaming[0]
                if target:
                    cls = str(target.get("class") or "").strip()
                    title = str(target.get("title") or "").strip()
        except Exception:
            pass

    if not cls and not title:
        return ""

    low_cls = cls.lower()
    if low_cls.startswith("steam_app_"):
        appid = low_cls.removeprefix("steam_app_").strip()
        if appid.isdigit():
            names = _steam_name_map(steam_root)
            if appid in names:
                return names[appid]
    if "cemu" in low_cls:
        cleaned = _clean_cemu_title(title)
        if cleaned and cleaned.lower() != "cemu":
            return cleaned
    if low_cls in {"steam", "heroic", "lutris", "kitty", "foot", "zen", "discord", "spotify", ""}:
        return ""
    if title:
        return title[:48]
    return cls[:48]


def _sessions_path() -> Path:
    return _state_home() / "veyra" / "game_sessions.json"


def _atomic_write_json(path: Path, payload: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, tmp_name = tempfile.mkstemp(prefix=".game-sessions-", suffix=".tmp", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
            fh.flush()
            os.fsync(fh.fileno())
        os.chmod(tmp_name, 0o600)
        os.replace(tmp_name, path)
    finally:
        try:
            os.unlink(tmp_name)
        except FileNotFoundError:
            pass


def log_session(game: str, seconds: int, now_ts: int | None = None) -> dict:
    clean_game = (game or "Gaming Session").strip()[:80] or "Gaming Session"
    dur = max(1, int(seconds))
    ts = int(now_ts if now_ts is not None else dt.datetime.now(dt.timezone.utc).timestamp())
    path = _sessions_path()
    sessions: list[dict] = []
    if path.is_file():
        try:
            loaded = json.loads(path.read_text(encoding="utf-8"))
            if isinstance(loaded, list):
                sessions = [s for s in loaded if isinstance(s, dict)]
        except (OSError, ValueError):
            sessions = []
    sessions.append({"ts": ts, "game": clean_game, "seconds": dur})
    if len(sessions) > 100:
        sessions = sessions[-100:]
    _atomic_write_json(path, sessions)

    now_dt = dt.datetime.fromtimestamp(ts, tz=dt.timezone.utc)
    today_start = now_dt.replace(hour=0, minute=0, second=0, microsecond=0).timestamp()
    week_start = ts - 7 * 86400
    total_today = sum(int(s.get("seconds", 0)) for s in sessions if int(s.get("ts", 0)) >= today_start)
    total_week = sum(int(s.get("seconds", 0)) for s in sessions if int(s.get("ts", 0)) >= week_start)
    return {
        "totalTodaySec": total_today,
        "totalWeekSec": total_week,
        "ludusaviAvailable": bool(shutil.which("ludusavi")),
    }


def main(argv: list[str]) -> int:
    if not argv:
        print(json.dumps([]))
        return 0
    cmd = argv[0]
    if cmd == "list":
        print(json.dumps(list_games(), ensure_ascii=False))
        return 0
    if cmd == "detect-active":
        win_class = argv[1] if len(argv) >= 2 else ""
        win_title = argv[2] if len(argv) >= 3 else ""
        print(json.dumps({"game": detect_active_game(win_class, win_title)}, ensure_ascii=False))
        return 0
    if cmd == "log-session" and len(argv) >= 3:
        try:
            secs = int(float(argv[2]))
        except ValueError:
            secs = 1
        print(json.dumps(log_session(argv[1], secs), ensure_ascii=False))
        return 0
    print(json.dumps({"error": "unknown command"}))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
