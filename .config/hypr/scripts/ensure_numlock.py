#!/usr/bin/env python3
"""Re-sync NumLock modifiers and hardware LEDs on Hyprland via uinput."""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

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


def list_keyboards() -> list[dict]:
    try:
        proc = subprocess.run(
            ["hyprctl", "-j", "devices"],
            capture_output=True,
            text=True,
            timeout=2,
            check=False,
        )
        if proc.returncode != 0:
            return []
        data = json.loads(proc.stdout)
    except (OSError, subprocess.SubprocessError, ValueError):
        return []
    keyboards = data.get("keyboards")
    return keyboards if isinstance(keyboards, list) else []


def get_keyboard_by_name(name: str) -> dict | None:
    for kb in list_keyboards():
        if str(kb.get("name", "")) == name:
            return kb
    return None


def get_main_keyboard() -> dict | None:
    keyboards = list_keyboards()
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


def main(argv: list[str] | None = None) -> int:
    args = sys.argv[1:] if argv is None else argv
    if_off_only = "--if-off" in args

    kb = get_main_keyboard()
    deadline = time.monotonic() + 1.5
    while kb is None and time.monotonic() < deadline:
        time.sleep(0.1)
        kb = get_main_keyboard()

    if kb is None:
        log_line("no keyboard found within 1.5s")
        return 0

    name = str(kb.get("name", ""))
    before_num = kb.get("numLock")
    before_idx = kb.get("active_layout_index")
    before_led = get_led()

    if if_off_only and before_num is True and before_led == "1":
        log_line(
            f"kb={name} before(num={before_num},idx={before_idx},led={before_led}) skipped (--if-off)"
        )
        return 0

    try:
        import evdev
        from evdev import ecodes
    except ImportError:
        log_line(f"kb={name} python-evdev unavailable; skipped")
        return 0

    try:
        ui = evdev.UInput({ecodes.EV_KEY: [ecodes.KEY_NUMLOCK]}, name="veyra-numlock-sync")
    except OSError as exc:
        log_line(f"kb={name} uinput unavailable ({exc}); skipped")
        return 0

    def tap_numlock() -> None:
        ui.write(ecodes.EV_KEY, ecodes.KEY_NUMLOCK, 1)
        ui.syn()
        ui.write(ecodes.EV_KEY, ecodes.KEY_NUMLOCK, 0)
        ui.syn()

    mid_num = None
    mid_idx = None
    mid_led = "?"
    taps = 0
    try:
        attach_deadline = time.monotonic() + 1.5
        while get_keyboard_by_name("veyra-numlock-sync") is None:
            if time.monotonic() >= attach_deadline:
                log_line(f"kb={name} veyra-numlock-sync not registered within 1.5s; skipped")
                return 0
            time.sleep(0.05)
        time.sleep(0.05)
        if before_num is True:
            tap_numlock()
            taps += 1
            time.sleep(0.08)
            mid_kb = get_keyboard_by_name(name) or get_main_keyboard() or {}
            mid_num = mid_kb.get("numLock")
            mid_idx = mid_kb.get("active_layout_index")
            mid_led = get_led()

            tap_numlock()
            taps += 1
            time.sleep(0.08)
        else:
            tap_numlock()
            taps += 1
            time.sleep(0.08)

        check_kb = get_keyboard_by_name(name) or get_main_keyboard() or {}
        if check_kb.get("numLock") is False:
            tap_numlock()
            taps += 1
            time.sleep(0.08)
    except OSError as exc:
        log_line(f"kb={name} uinput write failed ({exc})")
    finally:
        ui.close()

    time.sleep(0.05)
    after_kb = get_keyboard_by_name(name) or get_main_keyboard() or {}
    after_num = after_kb.get("numLock")
    after_idx = after_kb.get("active_layout_index")
    after_led = get_led()

    if before_num is True:
        log_line(
            f"kb={name} before(num={before_num},idx={before_idx},led={before_led}) "
            f"mid(num={mid_num},idx={mid_idx},led={mid_led}) taps={taps} "
            f"after(num={after_num},idx={after_idx},led={after_led})"
        )
    else:
        log_line(
            f"kb={name} before(num={before_num},idx={before_idx},led={before_led}) "
            f"taps={taps} after(num={after_num},idx={after_idx},led={after_led})"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
