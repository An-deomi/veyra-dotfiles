#!/usr/bin/env python3
import sys

sys.dont_write_bytecode = True

import fcntl
import json
import os
import subprocess
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from core.io_utils import atomic_write_json, read_json_dict
from core.status_report import StatusReport
from color_utils import (
    blend_hex, get_brightness, resolve_color, sanitize_color,
    contrast_ratio, ensure_contrast,
)
from theme_appliers import kcolorscheme

from theme_appliers import (
    btop,
    gtk,
    hyprland,
    hyprtoolkit,
    kitty,
    lazygit,
    nvim,
    qt,
    sddm_stage,
    starship,
    svg_assets,
)
from xdg_paths import cache_home, config_home, data_home, is_live_session, state_home


DEFAULT_DARK_SCHEME = {
    "name": "Default",
    "generateFromWallpaper": True,
    "wallpaperIsDark": True,
    "bgOpacity": 1,
    "bg": "#030107",
    "opaqueBg": "#030107",
    "fg": "#d1d1d1",
    "accent": "#a77ef5",
    "accentComplementary": "#f57eb6",
    "shadow": "#bf000000",
}


def _seed_default_colorscheme(home, state_file):
    """Seed a valid colorscheme.json on fresh installs before any wallpaper is cached."""
    wp_cache = os.path.join(str(cache_home(home)), "quickshell", "wallpaper_colorscheme.json")
    seed = None
    if os.path.isfile(wp_cache):
        try:
            with open(wp_cache, "r", encoding="utf-8") as handle:
                candidate = json.load(handle)
            if isinstance(candidate, dict) and all(k in candidate for k in ("bg", "fg", "accent")):
                seed = candidate
        except (OSError, UnicodeError, ValueError):
            seed = None
    if seed is None:
        seed = dict(DEFAULT_DARK_SCHEME)

    state_dir = os.path.dirname(state_file)
    os.makedirs(state_dir, mode=0o700, exist_ok=True)
    fd, tmp_path = tempfile.mkstemp(prefix=".colorscheme-", suffix=".tmp", dir=state_dir)
    try:
        os.fchmod(fd, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(seed, stream, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(tmp_path, state_file)
        print(f"Veyra theme: seeded initial colorscheme at {state_file}")
        return True
    except OSError as exc:
        print(f"Veyra theme: could not seed initial colorscheme ({exc})")
        try:
            if os.path.exists(tmp_path):
                os.unlink(tmp_path)
        except OSError:
            pass
        return False


def _run_applier(name, callback, *args, report=None, **kwargs):
    """Run one integration without preventing later integrations from running."""
    t0 = time.perf_counter()
    try:
        res = callback(*args, **kwargs)
        ms = (time.perf_counter() - t0) * 1000.0
        print(f"Veyra theme applier [{name}]: OK")
        if report is not None:
            status = "unchanged" if res is False else "ok"
            report.record("applier", name, status, "", ms)
        return True
    except Exception as exc:
        ms = (time.perf_counter() - t0) * 1000.0
        print(f"Veyra theme applier [{name}] failed: {type(exc).__name__}: {exc}")
        if report is not None:
            report.record("applier", name, "failed", f"{type(exc).__name__}: {exc}", ms)
        return False


def _acquire_latest_wins_lock(home):
    """Coalesce rapid back-to-back apply_theme runs so only the newest run executes."""
    state_dir = state_home(home) / "veyra"
    try:
        state_dir.mkdir(parents=True, exist_ok=True)
        ticket = f"{os.getpid()}:{time.monotonic_ns()}"
        gen_path = state_dir / ".apply_theme.gen"
        fd, tmp_name = tempfile.mkstemp(prefix=".apply_theme.gen.", dir=str(state_dir))
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                handle.write(ticket)
            os.replace(tmp_name, gen_path)
        except BaseException:
            try:
                os.unlink(tmp_name)
            except OSError:
                pass
            raise

        lock_path = state_dir / ".apply_theme.lock"
        lock_file = open(lock_path, "a+", encoding="utf-8")
        fcntl.flock(lock_file.fileno(), fcntl.LOCK_EX)

        try:
            current_ticket = gen_path.read_text(encoding="utf-8").strip()
        except OSError:
            current_ticket = ticket
        if current_ticket != ticket:
            lock_file.close()
            return None, True
        return lock_file, False
    except OSError:
        return None, False


def main():
    home = os.environ.get("HOME", "")
    lock_handle, superseded = _acquire_latest_wins_lock(home)
    if superseded:
        print("Veyra theme: superseded by newer apply_theme request; exiting early.")
        return
    try:
        _apply_theme_locked(home)
    finally:
        if lock_handle is not None:
            try:
                fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
                lock_handle.close()
            except OSError:
                pass


def _apply_theme_locked(home):
    # Active palette lives in the state dir; fall back to the legacy cache copy.
    state_file = os.path.join(str(state_home(home)), "veyra", "colorscheme.json")
    legacy_file = os.path.join(str(cache_home(home)), "quickshell", "colorscheme.json")
    cache_file = state_file if os.path.exists(state_file) else legacy_file

    if not os.path.exists(cache_file):
        if _seed_default_colorscheme(home, state_file):
            cache_file = state_file
        else:
            print("Colorscheme cache not found.")
            return

    try:
        with open(cache_file, "r", encoding="utf-8") as f:
            data = json.load(f)
    except (OSError, UnicodeError, ValueError) as exc:
        print(f"Veyra theme: colorscheme cache is unreadable ({exc}); leaving integrations unchanged.")
        return
    if not isinstance(data, dict):
        print("Veyra theme: colorscheme cache is not a JSON object; leaving integrations unchanged.")
        return

    # Dynamic applier preferences are stored by SettingsService.qml.
    # Missing keys default to True to preserve existing behavior.
    prefs_file = os.path.join(str(state_home(home)), "veyra", "settings_prefs.json")
    if not os.path.exists(prefs_file):
        prefs_file = os.path.join(str(cache_home(home)), "quickshell", "settings_prefs.json")
    try:
        with open(prefs_file, "r", encoding="utf-8") as f:
            settings_prefs = json.load(f)
        if not isinstance(settings_prefs, dict):
            settings_prefs = {}
    except (OSError, ValueError):
        settings_prefs = {}

    def applier_enabled(key):
        return bool(settings_prefs.get(key, True))

    bg = sanitize_color(data.get("bg", "#000000"))
    opaqueBg = sanitize_color(data.get("opaqueBg", bg))
    fg = sanitize_color(data.get("fg", "#ffffff"))
    accent = sanitize_color(data.get("accent", "#a77ef5"))
    accentComplementary = sanitize_color(data.get("accentComplementary", "#f57eb6"))
    shadow = sanitize_color(data.get("shadow", "#000000"))

    requested_fg = fg
    requested_accent = accent
    requested_complementary = accentComplementary
    fg = ensure_contrast(fg, bg, 4.5)
    accent = ensure_contrast(accent, bg, 3.0)
    accentComplementary = ensure_contrast(accentComplementary, bg, 3.0)
    try:
        print(
            "Veyra contrast check: "
            f"text/background {contrast_ratio(fg, bg):.2f}:1 (target 4.5:1); "
            f"accent/background {contrast_ratio(accent, bg):.2f}:1 (target 3:1)."
        )
        if fg != requested_fg or accent != requested_accent or accentComplementary != requested_complementary:
            print("Veyra: adjusted low-contrast palette colors for readability.")
    except (TypeError, ValueError):
        print("Veyra: could not calculate contrast for one or more palette colors.")

    brightness = get_brightness(bg)
    is_dark = brightness <= 0.5

    # Derive overlayBase and all alpha/blended surfaces
    overlay_fallback = blend_hex(accent, fg, 0.7 if is_dark else 1.0)
    overlayBase = resolve_color(data.get("overlayBase"), bg, fallback=overlay_fallback)

    bgSecondary = resolve_color(
        data.get("bgSecondary"),
        bg,
        fallback=blend_hex(overlayBase, bg, 0.06 if is_dark else 0.10),
    )
    bgTertiary = resolve_color(
        data.get("bgTertiary"),
        bg,
        fallback=blend_hex(overlayBase, bg, 0.02 if is_dark else 0.04),
    )
    bgAccent = resolve_color(
        data.get("bgAccent"),
        bg,
        fallback=blend_hex(accent, bg, 0.15 if is_dark else 0.30),
    )
    bgAccentComplementary = resolve_color(
        data.get("bgAccentComplementary"),
        bg,
        fallback=blend_hex(accentComplementary, bg, 0.15 if is_dark else 0.30),
    )
    muted = resolve_color(data.get("muted"), bg, fallback=blend_hex(fg, bg, 0.40))
    border = resolve_color(
        data.get("border"),
        bg,
        fallback=blend_hex(fg, bg, 0.10 if is_dark else 0.20),
    )

    colors = {
        "bg": bg,
        "opaqueBg": opaqueBg,
        "fg": fg,
        "overlayBase": overlayBase,
        "bgSecondary": bgSecondary,
        "bgTertiary": bgTertiary,
        "bgAccent": bgAccent,
        "bgAccentComplementary": bgAccentComplementary,
        "muted": muted,
        "border": border,
        "accent": accent,
        "accentComplementary": accentComplementary,
        "shadow": shadow,
        "is_dark": is_dark,
    }

    # Add Matugen dark + light palettes once (cached in memory & on disk) so
    # app_theme_manager and custom_template_manager never re-invoke matugen.
    scheme_type = settings_prefs.get("matugenSchemeType", "auto")
    contrast = settings_prefs.get("matugenContrast", 0.0)
    colors["matugen_scheme_type"] = scheme_type
    colors["matugen_contrast"] = contrast
    try:
        from matugen_palette import generate_both as generate_matugen_both
        dark_m3, light_m3 = generate_matugen_both(
            accent,
            scheme_type=scheme_type,
            contrast=contrast,
            home=home,
        )
        colors["_m3_dark"] = dark_m3
        colors["_m3_light"] = light_m3
        colors.update(dark_m3 if is_dark else light_m3)
    except Exception as e:
        print(f"Matugen palette generation failed; keeping Veyra colors: {e}")

    # Harmonized 16-colour ANSI palette shared by Kitty, Foot and templates.
    try:
        from color_utils import terminal_palette
        colors.update(terminal_palette(colors))
    except Exception as e:
        print(f"Terminal palette generation failed: {e}")

    report = StatusReport(home)
    report.set_meta(
        schemeType=scheme_type,
        contrast=contrast,
        accent=accent,
        isDark=is_dark,
    )

    # Track the KDE and Qt palettes used by the system file chooser.
    chooser_palette_files = (
        data_home(home) / "color-schemes/Veyra.colors",
        config_home(home) / "qt6ct/colors/Veyra.conf",
    )
    chooser_palette_before = tuple(
        path.read_bytes() if path.is_file() else None
        for path in chooser_palette_files
    )

    # Keep KDE -> Qt -> GTK ordered in one worker while independent appliers fan out in parallel.
    def _run_desktop_toolkits():
        if applier_enabled("dynamicThemeKColorSchemeEnabled"):
            _run_applier("KColorScheme", kcolorscheme.apply, home, colors, report=report)
        else:
            report.record("applier", "KColorScheme", "skipped", "disabled")
        if applier_enabled("dynamicThemeQtEnabled"):
            _run_applier(
                "Qt",
                qt.apply,
                home,
                colors,
                preserve_kcolorscheme=applier_enabled("dynamicThemeKColorSchemeEnabled"),
                report=report,
            )
        else:
            report.record("applier", "Qt", "skipped", "disabled")
        if applier_enabled("dynamicThemeGtkEnabled"):
            _run_applier("GTK", gtk.apply, home, colors, report=report)
        else:
            report.record("applier", "GTK", "skipped", "disabled")

    parallel_tasks = [(_run_desktop_toolkits, (), {})]
    optional_appliers = (
        ("dynamicThemeKittyEnabled", "Kitty", kitty.apply),
        ("dynamicThemeNeovimEnabled", "Neovim", nvim.apply),
        ("dynamicThemeStarshipEnabled", "Starship", starship.apply),
        ("dynamicThemeBtopEnabled", "Btop", btop.apply),
        ("dynamicThemeSvgAssetsEnabled", "SVG assets", svg_assets.apply),
        ("dynamicThemeLazygitEnabled", "LazyGit", lazygit.apply),
    )
    for pref_key, label, fn in optional_appliers:
        if applier_enabled(pref_key):
            parallel_tasks.append((_run_applier, (label, fn, home, colors), {"report": report}))
        else:
            report.record("applier", label, "skipped", "disabled")

    if applier_enabled("dynamicThemeHyprlandEnabled"):
        parallel_tasks.append((_run_applier, ("Hyprland", hyprland.apply, home, colors), {"report": report}))
        # hyprtoolkit consumes the same palette and has no user-facing toggle.
        parallel_tasks.append((_run_applier, ("Hyprtoolkit", hyprtoolkit.apply, home, colors), {"report": report}))
    else:
        report.record("applier", "Hyprland", "skipped", "disabled")

    # Auto-stage Veyra Glass SDDM theme (user-level only, no sudo).
    parallel_tasks.append((_run_applier, ("SDDM Stage", sddm_stage.apply, home, colors), {"report": report}))

    with ThreadPoolExecutor(max_workers=min(6, len(parallel_tasks))) as pool:
        futures = [pool.submit(fn, *args, **kwargs) for fn, args, kwargs in parallel_tasks]
        for fut in futures:
            fut.result()

    live_session = is_live_session(home)

    # Notify running toolkit applications in-process (avoids extra Python startup overhead).
    want_gtk = applier_enabled("dynamicThemeGtkEnabled")
    want_qt = applier_enabled("dynamicThemeQtEnabled")
    want_kde = applier_enabled("dynamicThemeKColorSchemeEnabled")
    if live_session and (want_gtk or want_qt or want_kde):
        try:
            import refresh_live_themes
            home_path = Path(home) if home else Path.home()
            actions = []
            if want_kde:
                actions.extend(refresh_live_themes.notify_kde(home_path, False))
            if want_qt:
                actions.extend(refresh_live_themes.refresh_qt(home_path, False))
            if want_gtk:
                actions.extend(refresh_live_themes.refresh_gtk(home_path, False))
            for action in actions:
                print("Veyra live theme:", action)
        except Exception as exc:
            print(f"Veyra live theme refresh failed: {exc}")

    try:
        from app_theme_manager import apply as apply_app_theme_manager
        apply_app_theme_manager(home, colors, report=report)
    except Exception as e:
        print(f"Veyra app theme manager failed: {e}")
        report.record("app", "App Theme Manager", "failed", str(e))

    # Apply user-imported custom templates after Veyra's built-in integrations.
    # The renderer never executes template shell hooks.
    try:
        from custom_template_manager import apply_enabled as apply_custom_templates
        apply_custom_templates(home, colors, report=report)
    except Exception as e:
        print(f"Veyra custom templates failed: {e}")
        report.record("custom", "Custom Templates", "failed", str(e))

    report.save()

    # Refresh the KDE file chooser only when its generated palette changes.
    chooser_palette_after = tuple(
        path.read_bytes() if path.is_file() else None
        for path in chooser_palette_files
    )

    if live_session and chooser_palette_after != chooser_palette_before:
        try:
            result = subprocess.run(
                [
                    "systemctl", "--user", "try-restart",
                    "plasma-xdg-desktop-portal-kde.service",
                ],
                capture_output=True,
                text=True,
                timeout=12,
                check=False,
            )
            if result.returncode == 0:
                print("Veyra: KDE file-picker palette changed; portal refresh requested.")
            else:
                detail = (result.stderr or result.stdout).strip()
                print(f"Veyra: KDE file-picker refresh failed: {detail}")
        except (OSError, subprocess.SubprocessError) as exc:
            print(f"Veyra: could not refresh the KDE file picker: {exc}")

if __name__ == "__main__":
    main()
