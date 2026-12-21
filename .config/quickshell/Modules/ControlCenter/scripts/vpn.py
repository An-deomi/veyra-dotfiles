#!/usr/bin/env python3
"""Inspect and toggle NetworkManager VPN/WireGuard connections (e.g. ProtonVPN).

Stdlib-only. Reuses killswitch-safe VPN detection matching wifi.py.
Subcommands:
  status
  toggle [profile_name]
"""
from __future__ import annotations

import json
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True

VPN_TYPES = {"vpn", "wireguard", "tun", "tap"}
SKIP_TOKENS = ("killswitch", "kill-switch", "kill switch", "ipv6leak")


def _run(cmd: list[str], timeout: int = 8) -> subprocess.CompletedProcess | None:
    try:
        return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except Exception:
        return None


def _split_nmcli_fields(line: str) -> list[str]:
    fields: list[str] = []
    buf: list[str] = []
    escape = False
    for ch in line:
        if escape:
            buf.append(ch)
            escape = False
        elif ch == "\\":
            escape = True
        elif ch == ":":
            fields.append("".join(buf))
            buf = []
        else:
            buf.append(ch)
    fields.append("".join(buf))
    return fields


def looks_like_vpn(device: str, conn_type: str, name: str) -> bool:
    values = [str(x or "").strip().lower() for x in (device, conn_type, name)]
    joined = " ".join(values)
    if any(tok in joined for tok in SKIP_TOKENS):
        return False
    if values[1] in VPN_TYPES:
        return True
    if values[0].startswith(("proton", "wg", "tun", "tap", "vpn", "warp", "cloudflarewarp", "nordlynx", "mullvad")):
        return True
    return any(tok in joined for tok in ("proton vpn", "protonvpn", "openvpn", "wireguard", "cloudflarewarp", "private internet access"))


def parse_connections(raw_output: str) -> dict:
    profiles: list[dict] = []
    active_conn: dict | None = None
    for line in (raw_output or "").splitlines():
        fields = _split_nmcli_fields(line)
        if len(fields) < 4:
            continue
        name, conn_type, device, state = [f.strip() for f in fields[:4]]
        if not looks_like_vpn(device, conn_type, name):
            continue
        is_active = state.lower() == "activated"
        entry = {
            "name": name,
            "type": conn_type,
            "device": device,
            "active": is_active,
        }
        profiles.append(entry)
        if is_active and active_conn is None:
            active_conn = entry

    return {
        "active": active_conn is not None,
        "name": active_conn["name"] if active_conn else "",
        "device": active_conn["device"] if active_conn else "",
        "type": active_conn["type"] if active_conn else "",
        "profiles": profiles,
        "hasProtonApp": bool(shutil.which("protonvpn-app")),
    }


def get_status() -> dict:
    res = _run(["nmcli", "-t", "-f", "NAME,TYPE,DEVICE,STATE", "connection", "show"], timeout=5)
    if res is None or res.returncode != 0:
        return {
            "active": False,
            "name": "",
            "device": "",
            "type": "",
            "profiles": [],
            "hasProtonApp": bool(shutil.which("protonvpn-app")),
        }
    return parse_connections(res.stdout)


def toggle_vpn(profile_name: str = "") -> dict:
    status = get_status()
    target_req = (profile_name or "").strip()

    if status["active"] and (not target_req or target_req == status["name"]):
        down_name = status["name"]
        res = _run(["nmcli", "connection", "down", down_name], timeout=12)
        ok = res is not None and res.returncode == 0
        return {
            "ok": ok,
            "action": "down",
            "name": down_name,
            "error": "" if ok else (res.stderr.strip() if res else "nmcli failed"),
        }

    chosen = target_req
    if not chosen and status["profiles"]:
        chosen = status["profiles"][0]["name"]

    if not chosen:
        if status["hasProtonApp"]:
            try:
                subprocess.Popen(
                    ["protonvpn-app"],
                    stdout=subprocess.DEVNULL,
                    stderr=subprocess.DEVNULL,
                    start_new_session=True,
                )
                return {"ok": True, "action": "launch-app", "name": "Proton VPN"}
            except Exception as exc:
                return {"ok": False, "action": "launch-app", "error": str(exc)}
        return {"ok": False, "action": "none", "error": "No VPN profiles found"}

    res = _run(["nmcli", "connection", "up", chosen], timeout=20)
    ok = res is not None and res.returncode == 0
    return {
        "ok": ok,
        "action": "up",
        "name": chosen,
        "error": "" if ok else (res.stderr.strip() if res else "nmcli failed"),
    }


def main(argv: list[str]) -> int:
    cmd = argv[0] if argv else "status"
    if cmd == "status":
        print(json.dumps(get_status(), ensure_ascii=False))
        return 0
    if cmd == "toggle":
        prof = argv[1] if len(argv) >= 2 else ""
        print(json.dumps(toggle_vpn(prof), ensure_ascii=False))
        return 0
    print(json.dumps({"ok": False, "error": "unknown command"}))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
