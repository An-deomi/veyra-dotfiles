"""Minimal app-specific reload, profile, and restore hooks for built-in app templates."""
from __future__ import annotations

import hashlib
import json
import os
import re
import shutil
import subprocess
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Callable

from .io_utils import atomic_write_text
from xdg_paths import config_home, data_home, is_live_session

USERJS_BEGIN = "// VEYRA APP THEMES: ZEN BEGIN"
USERJS_END = "// VEYRA APP THEMES: ZEN END"


@dataclass
class HookContext:
    template_id: str
    folder: Path
    meta: dict[str, Any]
    home: Path
    config_root: Path
    cache_root: Path
    originals_dir: Path
    colors: dict[str, Any]
    mappings: dict[str, str]
    outputs: list[tuple[Path, bytes]]
    changed_paths: set[Path]
    was_active: bool
    render_text: Callable[[str, dict[str, Any], dict[str, str] | None], str]
    emit: Callable[[str, bool], None]


def _snapshot_file(originals_dir: Path, app: str, target: Path) -> None:
    target = Path(target).expanduser()
    digest = hashlib.sha256(str(target).encode("utf-8")).hexdigest()
    record = originals_dir / app / (digest + ".json")
    backup = originals_dir / app / (digest + ".original")
    if record.exists():
        return
    record.parent.mkdir(parents=True, exist_ok=True)
    existed = target.is_file()
    if existed:
        shutil.copy2(target, backup)
    atomic_write_text(
        record,
        json.dumps({"target": str(target), "existed": existed, "backup": str(backup)}, indent=2, sort_keys=True) + "\n",
        durable=True,
        skip_if_unchanged=True,
    )


def _restore_file(originals_dir: Path, app: str, target: Path) -> None:
    target = Path(target).expanduser()
    digest = hashlib.sha256(str(target).encode("utf-8")).hexdigest()
    record = originals_dir / app / (digest + ".json")
    backup = originals_dir / app / (digest + ".original")
    if not record.exists():
        return
    try:
        data = json.loads(record.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return
    if data.get("existed") and backup.is_file():
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(backup, target)
    else:
        try:
            target.unlink()
        except FileNotFoundError:
            pass


def _tree_record(originals_dir: Path, app: str, target: Path) -> tuple[Path, Path, Path]:
    target = Path(target).expanduser()
    digest = hashlib.sha256(str(target).encode("utf-8")).hexdigest()
    record = originals_dir / app / (digest + ".json")
    backup = originals_dir / app / (digest + ".original-tree")
    return target, record, backup


def _snapshot_tree(home: Path, originals_dir: Path, app: str, target: Path) -> None:
    target, record, backup = _tree_record(originals_dir, app, target)
    if record.exists():
        return
    record.parent.mkdir(parents=True, exist_ok=True)
    existed = target.is_dir()
    backup_source = None
    if existed:
        pattern_root = home / ".local/state/veyra-app-themes/backups"
        if pattern_root.is_dir():
            for icons_dir in sorted(pattern_root.glob("*/icons"), reverse=True):
                candidate = icons_dir / target.name
                if candidate.is_dir():
                    backup_source = candidate
                    break
        if backup_source is None:
            shutil.copytree(target, backup, symlinks=True)
            backup_source = backup
    atomic_write_text(
        record,
        json.dumps({"target": str(target), "existed": existed, "backup": str(backup_source) if backup_source else ""}, indent=2, sort_keys=True) + "\n",
        durable=True,
        skip_if_unchanged=True,
    )


def _restore_tree(originals_dir: Path, app: str, target: Path) -> None:
    target, record, _unused = _tree_record(originals_dir, app, target)
    if not record.exists():
        return
    try:
        data = json.loads(record.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return
    if target.is_symlink() or not target.is_dir():
        try:
            target.unlink()
        except FileNotFoundError:
            pass
    else:
        shutil.rmtree(target)
    if data.get("existed"):
        backup = Path(data.get("backup", ""))
        if backup.is_dir():
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copytree(backup, target, symlinks=True)


# --- Zen Browser ---

def _zen_profiles(home: Path) -> list[Path]:
    found: set[Path] = set()
    for base in (config_home(home) / "zen", Path(home) / ".zen"):
        if not base.is_dir():
            continue
        for root, dirs, files in os.walk(base):
            dirs[:] = [d for d in dirs if d not in {"cache", "storage", "crashes"}]
            if "prefs.js" in files:
                found.add(Path(root))
    return sorted(found)


def _update_import(css_file: Path, import_path: str, enable: bool) -> None:
    css_file.parent.mkdir(parents=True, exist_ok=True)
    text = css_file.read_text(encoding="utf-8", errors="replace") if css_file.is_file() else ""
    lines = [
        line
        for line in text.splitlines()
        if import_path not in line and (not enable or "/noctalia/zen-browser/zen-user" not in line)
    ]
    if enable:
        lines.insert(0, f'@import "{import_path}";')
    updated = "\n".join(lines)
    if text.endswith("\n") and updated:
        updated += "\n"
    if updated != text:
        atomic_write_text(css_file, updated, durable=True, skip_if_unchanged=True)


def _update_user_js(user_js: Path, enable: bool) -> None:
    user_js.parent.mkdir(parents=True, exist_ok=True)
    text = user_js.read_text(encoding="utf-8", errors="replace") if user_js.is_file() else ""
    output: list[str] = []
    inside = False
    for line in text.splitlines():
        if line.strip() == USERJS_BEGIN:
            inside = True
            continue
        if line.strip() == USERJS_END:
            inside = False
            continue
        if not inside:
            output.append(line)
    if enable:
        if output and output[-1].strip():
            output.append("")
        output.extend([
            USERJS_BEGIN,
            'user_pref("devtools.chrome.enabled", true);',
            'user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);',
            USERJS_END,
        ])
    updated = "\n".join(output).rstrip() + ("\n" if output else "")
    if updated != text:
        atomic_write_text(user_js, updated, durable=True, skip_if_unchanged=True)


def hook_zen_browser(ctx: HookContext, enabled: bool) -> None:
    output = ctx.cache_root / "zen-browser"
    chrome_out = output / "zen-userChrome.css"
    content_out = output / "zen-userContent.css"
    profiles = _zen_profiles(ctx.home)
    if enabled:
        for profile in profiles:
            _update_import(profile / "chrome/userChrome.css", str(chrome_out), True)
            _update_import(profile / "chrome/userContent.css", str(content_out), True)
            _update_user_js(profile / "user.js", True)
    elif ctx.was_active:
        for profile in profiles:
            _update_import(profile / "chrome/userChrome.css", str(chrome_out), False)
            _update_import(profile / "chrome/userContent.css", str(content_out), False)
            _update_user_js(profile / "user.js", False)
        for target in (chrome_out, content_out):
            target.unlink(missing_ok=True)


# --- Spotify / Spicetify ---

def _spicetify_bin(home: Path) -> str | None:
    found = shutil.which("spicetify")
    if found:
        return found
    local_bin = Path(home).expanduser() / ".spicetify/spicetify"
    return str(local_bin) if local_bin.is_file() else None


def _run_spicetify(home: Path) -> None:
    spicetify = _spicetify_bin(home)
    if not spicetify:
        print("Veyra app themes: Spicetify command not found; generated color.ini files are ready but weren't applied.")
        return
    try:
        result = subprocess.run(
            [spicetify, "-q", "apply", "--no-restart"],
            check=False, timeout=60, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
        )
        if result.returncode != 0:
            print("Veyra app themes: Spicetify apply returned non-zero; check `spicetify` output if Spotify did not update.")
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"Veyra app themes: could not run Spicetify apply: {exc}")


def _refresh_spicetify(home: Path) -> bool:
    spicetify = _spicetify_bin(home)
    if not spicetify:
        print("Veyra: Spicetify not found; skipped Spotify refresh.")
        return False
    try:
        result = subprocess.run(
            [spicetify, "-q", "refresh", "--no-restart"],
            check=False, timeout=60, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
        )
        if result.returncode != 0:
            print("Veyra: Spicetify refresh failed: " + (result.stderr.strip() or f"exit code {result.returncode}"))
            return False
        return True
    except (OSError, subprocess.SubprocessError) as exc:
        print(f"Veyra: Spotify theme refresh failed: {exc}")
        return False


def _reload_spotify_ui(home: Path) -> None:
    if not is_live_session(home) or not shutil.which("hyprctl"):
        return
    try:
        clients = subprocess.run(["hyprctl", "-j", "clients"], check=False, timeout=5, capture_output=True, text=True)
        active = subprocess.run(["hyprctl", "-j", "activeworkspace"], check=False, timeout=5, capture_output=True, text=True)
        if clients.returncode != 0 or active.returncode != 0:
            return
        client_list = json.loads(clients.stdout)
        active_workspace = json.loads(active.stdout)
        active_id = str(active_workspace.get("id", ""))
        visible = any(
            str(client.get("class", "")).lower() == "spotify"
            and client.get("mapped", True)
            and not client.get("hidden", False)
            and str((client.get("workspace") or {}).get("id", "")) == active_id
            for client in client_list
        )
        if not visible:
            return
        subprocess.run(
            ["hyprctl", "dispatch", "hl.dsp.send_shortcut({ mods = 'CTRL + SHIFT', key = 'R', window = 'class:Spotify' })"],
            check=False, timeout=5, capture_output=True, text=True,
        )
    except (OSError, ValueError, TypeError, subprocess.SubprocessError):
        pass


def hook_spicetify(ctx: HookContext, enabled: bool) -> None:
    if enabled:
        files_changed = len(ctx.changed_paths) > 0
        if ctx.was_active:
            if files_changed:
                if not _refresh_spicetify(ctx.home):
                    return
            else:
                print("Veyra app themes: Spicetify files unchanged; skipped refresh.")
        else:
            _run_spicetify(ctx.home)
        if files_changed or not ctx.was_active:
            _reload_spotify_ui(ctx.home)
    elif ctx.was_active:
        _run_spicetify(ctx.home)
        _reload_spotify_ui(ctx.home)


# --- Papirus Icons ---

_PAPIRUS_APPLY_WRAPPER = r"""#!/usr/bin/env bash
set -euo pipefail
HERE="$(cd -- "$(dirname -- "$0")" && pwd)"
COLOR_FILE="$HERE/colors-final"
[[ -f "$COLOR_FILE" ]] || exit 1
exec 9>"$HERE/apply-papirus.lock"
flock 9
mapfile -t lines < "$COLOR_FILE"
TARGET="${lines[0]//[# ]/}"
[[ ${#TARGET} -ge 6 ]] || exit 1
TARGET=${TARGET:0:6}
TR=$((16#${TARGET:0:2})); TG=$((16#${TARGET:2:2})); TB=$((16#${TARGET:4:2}))
MAPPING="${lines[${#lines[@]}-1]}"
closest=$(awk -v r="$TR" -v g="$TG" -v b="$TB" -v m="$MAPPING" '
function rgb2hsv(r,g,b, mx,mn,d,h,s,v,t) {
  r/=255; g/=255; b/=255
  mx = (r>g)?(r>b?r:b):(g>b?g:b); mn = (r<g)?(r<b?r:b):(g<b?g:b); v = mx; d = mx-mn
  if (d == 0) { s=0; h=0 } else { s=d/mx; if (mx==r) { t=(g-b)/d; if(t<0)t+=6; h=60*t } else if(mx==g) h=60*(((b-r)/d)+2); else h=60*(((r-g)/d)+4) }
  return h SUBSEP s SUBSEP v
}
BEGIN {
  WH=10; WS=1; WV=0.3; split(rgb2hsv(r,g,b), tgt, SUBSEP); th=tgt[1]; ts=tgt[2]; tv=tgt[3]; n=split(m, arr)
  for(i=1;i<=n;i++){ split(arr[i],p,":"); cr=strtonum("0x" substr(p[2],1,2)); cg=strtonum("0x" substr(p[2],3,2)); cb=strtonum("0x" substr(p[2],5,2)); split(rgb2hsv(cr,cg,cb),c,SUBSEP); ch=c[1]; cs=c[2]; cv=c[3]; dh=th-ch; if(dh<0)dh=-dh; if(dh>180)dh=360-dh; dh/=180; ds=ts-cs; dv=tv-cv; d=WH*(ts*cs)*dh*dh+WS*ds*ds+WV*dv*dv; if(min==""||d<min){min=d;name=p[1]}}
  print name
}')
SURFACE="${lines[1]//[# ]/}"
ICON_VARIANT="Papirus-Dark"
if [[ ${#SURFACE} -ge 6 ]]; then
  SURFACE=${SURFACE:0:6}; SR=$((16#${SURFACE:0:2})); SG=$((16#${SURFACE:2:2})); SB=$((16#${SURFACE:4:2})); LUMA=$(((SR*299+SG*587+SB*114)/1000)); ((LUMA>=128)) && ICON_VARIANT="Papirus-Light"
fi
if command -v gsettings >/dev/null 2>&1; then gsettings set org.gnome.desktop.interface icon-theme "$ICON_VARIANT" 2>/dev/null || true; fi
[[ -n "$closest" ]] || exit 1
if [[ -f "$HERE/last-applied-color" ]] && [[ "$(cat "$HERE/last-applied-color")" == "$closest" ]]; then
  exit 0
fi
APPLY_FAILED=0
for variant in Papirus Papirus-Dark Papirus-Light; do
  [[ -d "/usr/share/icons/$variant" ]] || continue
  ICON_HOME="${XDG_DATA_HOME:-$HOME/.local/share}/icons"
  if [[ ! -d "$ICON_HOME/$variant" ]]; then mkdir -p "$ICON_HOME"; cp -r "/usr/share/icons/$variant" "$ICON_HOME/"; fi
  "$HERE/papirus-folders" -t "$variant" -C "$closest" || { echo "papirus-folders failed for $variant" >&2; APPLY_FAILED=1; }
done
if [[ "$APPLY_FAILED" -eq 0 ]]; then
  printf '%s\n' "$closest" > "$HERE/last-applied-color"
else
  exit 1
fi
"""


def _get_icon_theme(home: Path, originals_dir: Path) -> None:
    if not is_live_session(home) or not shutil.which("gsettings"):
        return
    record = originals_dir / "papirus-icons" / "original-icon-theme.json"
    if record.exists():
        return
    record.parent.mkdir(parents=True, exist_ok=True)
    try:
        result = subprocess.run(["gsettings", "get", "org.gnome.desktop.interface", "icon-theme"], capture_output=True, text=True, timeout=4)
        if result.returncode == 0:
            value = result.stdout.strip()
            if len(value) >= 2 and value[0] == "'" and value[-1] == "'":
                value = value[1:-1]
            atomic_write_text(record, json.dumps({"value": value}, indent=2) + "\n", durable=True, skip_if_unchanged=True)
    except (OSError, subprocess.SubprocessError):
        pass


def _restore_icon_theme(home: Path, originals_dir: Path) -> None:
    if not is_live_session(home) or not shutil.which("gsettings"):
        return
    record = originals_dir / "papirus-icons" / "original-icon-theme.json"
    if not record.exists():
        return
    try:
        value = json.loads(record.read_text(encoding="utf-8")).get("value")
        if value:
            subprocess.run(["gsettings", "set", "org.gnome.desktop.interface", "icon-theme", value], check=False, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=4)
    except (OSError, ValueError, subprocess.SubprocessError):
        pass


def hook_papirus_icons(ctx: HookContext, enabled: bool) -> None:
    app = "papirus-icons"
    variants = ["Papirus", "Papirus-Dark", "Papirus-Light"]
    local_icons = data_home(ctx.home) / "icons"
    runtime = ctx.cache_root / app
    if not enabled:
        if runtime.is_dir() and shutil.which("flock"):
            try:
                subprocess.run(["flock", str(runtime / "apply-papirus.lock"), "true"], check=False, timeout=95, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            except (OSError, subprocess.SubprocessError):
                pass
        (runtime / "last-applied-color").unlink(missing_ok=True)
        if ctx.was_active:
            for variant in variants:
                _restore_tree(ctx.originals_dir, app, local_icons / variant)
            _restore_icon_theme(ctx.home, ctx.originals_dir)
        return

    for variant in variants:
        if (Path("/usr/share/icons") / variant).is_dir():
            _snapshot_tree(ctx.home, ctx.originals_dir, app, local_icons / variant)
    _get_icon_theme(ctx.home, ctx.originals_dir)
    runtime.mkdir(parents=True, exist_ok=True)
    helper_src = ctx.folder / "papirus-folders"
    if helper_src.is_file():
        papirus_helper = runtime / "papirus-folders"
        tmp_helper = runtime / f"papirus-folders.{os.getpid()}.tmp"
        shutil.copy2(helper_src, tmp_helper)
        os.chmod(tmp_helper, 0o755)
        os.replace(tmp_helper, papirus_helper)
    if not shutil.which("bash"):
        print("Veyra app themes: bash unavailable; cannot run papirus-folders helper.")
        return
    helper_script = runtime / "apply-papirus.sh"
    helper_tmp = helper_script.with_name(f"{helper_script.name}.{os.getpid()}.tmp")
    helper_tmp.write_text(_PAPIRUS_APPLY_WRAPPER, encoding="utf-8")
    os.chmod(helper_tmp, 0o755)
    os.replace(helper_tmp, helper_script)
    with (runtime / "apply-papirus.log").open("ab") as log_file:
        subprocess.Popen(
            ["timeout", "90s", "bash", str(helper_script)],
            stdin=subprocess.DEVNULL, stdout=log_file, stderr=subprocess.STDOUT,
            start_new_session=True, close_fds=True,
        )
    print("Veyra app themes: Papirus recolor queued in background (unchanged folder colors are skipped).")


# --- VSCodium ---

def _vscodium_targets(home: Path) -> list[Path]:
    roots = (
        Path(home) / ".vscode-oss/extensions",
        Path(home) / ".vscode/extensions",
        config_home(home) / "VSCodium/extensions",
        data_home(home) / "vscodium/extensions",
    )
    found: list[Path] = []
    for root in roots:
        if not root.is_dir():
            continue
        for package in root.glob("noctalia.noctaliatheme-*/package.json"):
            try:
                manifest = json.loads(package.read_text(encoding="utf-8"))
                if manifest.get("publisher", "").lower() != "noctalia":
                    continue
                for item in manifest.get("contributes", {}).get("themes", []):
                    if item.get("label") != "NoctaliaTheme" or not item.get("path"):
                        continue
                    theme_path = (package.parent / item["path"]).resolve()
                    if theme_path.is_file():
                        found.append(theme_path)
            except (OSError, ValueError, TypeError):
                continue
    return list(dict.fromkeys(found))


def hook_vscodium(ctx: HookContext, enabled: bool) -> None:
    app = "vscodium"
    targets = _vscodium_targets(ctx.home)
    if not enabled:
        if ctx.was_active:
            for target in targets:
                _restore_file(ctx.originals_dir, app, target)
        return
    if not targets:
        print("Veyra app themes: No installed NoctaliaTheme file found for VSCodium.")
        return
    template_file = ctx.folder / str(ctx.meta.get("templateFile") or "vscode-community.json")
    if not template_file.is_file():
        print(f"Veyra app themes: VSCodium template missing: {template_file}")
        return

    rendered = ctx.render_text(template_file.read_text(encoding="utf-8"), ctx.colors, ctx.mappings)
    document = json.loads(rendered)
    if not isinstance(document.get("colors"), dict):
        raise ValueError("VSCodium template has no valid workbench colors.")
    if not isinstance(document.get("tokenColors"), list):
        raise ValueError("VSCodium template has no valid syntax token rules.")

    for target in targets:
        _snapshot_file(ctx.originals_dir, app, target)
        atomic_write_text(target, rendered, durable=True, skip_if_unchanged=True)
    print("Veyra app themes: VSCodium declarative template applied.")


# --- Steam ---

def hook_steam(ctx: HookContext, enabled: bool) -> None:
    helper = ctx.home / ".local/bin/steam-veyra-theme"
    service = "steam-veyra-theme.service"
    if not enabled:
        if is_live_session(ctx.home):
            try:
                subprocess.run(["systemctl", "--user", "disable", "--now", service], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
            except (OSError, subprocess.SubprocessError):
                pass
            if helper.is_file():
                try:
                    subprocess.run([str(helper), "--clear"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=8)
                except (OSError, subprocess.SubprocessError):
                    pass
        return
    if not helper.is_file():
        print(f"Veyra app themes: Steam theme helper missing: {helper}")
        return
    if is_live_session(ctx.home):
        if not ctx.was_active:
            try:
                subprocess.run(["systemctl", "--user", "enable", "--now", service], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=5)
            except (OSError, subprocess.SubprocessError):
                pass
        try:
            subprocess.Popen(
                [str(helper), "--once"],
                stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                start_new_session=True, close_fds=True,
            )
        except OSError:
            pass


BUILTIN_HOOKS: dict[str, Callable[[HookContext, bool], None]] = {
    "builtin:zen-browser": hook_zen_browser,
    "builtin:spicetify": hook_spicetify,
    "builtin:papirus-icons": hook_papirus_icons,
    "builtin:vscodium": hook_vscodium,
    "builtin:steam": hook_steam,
}
