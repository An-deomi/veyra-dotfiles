#!/usr/bin/env python3
"""Re-sync NumLock modifiers and LEDs directly on Hyprland's main keyboard."""
from __future__ import annotations

from datetime import datetime
import glob
import json
import os
import subprocess
import time

LOG_PATH = os.path.join(
    os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}",
    "numlock-wake.log",
)


def get_main_keyboard() -> dict | None:
    try:
        proc = subprocess.run(
            ["hyprctl", "-j", "devices"],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
        if proc.returncode != 0:
            return None
        data = json.loads(proc.stdout)
    except (OSError, subprocess.SubprocessError, ValueError):
        return None

    keyboards = data.get("keyboards") or []
    if not keyboards:
        return None

    target = next((k for k in keyboards if k.get("main") is True), None)
    if target is None:
        target = next(
            (k for k in keyboards if "at-translated" in str(k.get("name", "")).lower()),
            keyboards[0],
        )
    return target


def get_led() -> str:
    paths = sorted(glob.glob("/sys/class/leds/*numlock*/brightness"))
    if not paths:
        return "?"
    vals: list[str] = []
    for path in paths:
        try:
            with open(path, encoding="utf-8") as f:
                vals.append(f.read().strip())
        except OSError:
            continue
    return ",".join(vals) if vals else "?"


def log_line(message: str) -> None:
    try:
        ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S.%f")[:-3]
        with open(LOG_PATH, "a", encoding="utf-8") as f:
            f.write(f"[{ts}] {message}\n")
    except OSError:
        pass


def main() -> int:
    kb = get_main_keyboard()
    deadline = time.monotonic() + 1.5
    while kb is None and time.monotonic() < deadline:
        time.sleep(0.1)
        kb = get_main_keyboard()

    if kb is None:
        log_line("no keyboard found within 1.5s")
        return 0

    name = str(kb.get("name", ""))
    layout = str(kb.get("layout", ""))
    before_num = kb.get("numLock")
    before_idx = kb.get("active_layout_index")
    before_led = get_led()

    if "," in layout:
        cmds = (
            ["hyprctl", "switchxkblayout", name, "next"],
            ["hyprctl", "switchxkblayout", name, "prev"],
        )
    else:
        cmds = (["hyprctl", "switchxkblayout", name, "0"],)

    rcs: list[int] = []
    for cmd in cmds:
        try:
            res = subprocess.run(cmd, capture_output=True, text=True, timeout=2, check=False)
            rcs.append(res.returncode)
        except (OSError, subprocess.SubprocessError):
            rcs.append(-1)

    time.sleep(0.05)
    after_kb = get_main_keyboard() or {}
    after_num = after_kb.get("numLock")
    after_idx = after_kb.get("active_layout_index")
    after_led = get_led()

    log_line(
        f"kb={name} before(num={before_num},idx={before_idx},led={before_led}) "
        f"rcs={rcs} after(num={after_num},idx={after_idx},led={after_led})"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
