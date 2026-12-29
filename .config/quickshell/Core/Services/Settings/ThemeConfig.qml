import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core

// Typography, cursor, wallpaper directory, matugen, and app-theming configuration domain.
Item {
    id: cfg

    property bool loaded: false

    signal dirty()

    property string fontFamily: "Geist"
    property real fontScale: 1
    property string wallpaperDirectory: XdgPaths.picturesDir + "/Wallpapers"
    property bool animatedWallpaperPlayback: true
    property bool pauseDesktopWhenCovered: false
    property string cursorTheme: "Bibata-Modern-Classic"
    property int cursorSize: Constants.size2Xl
    property string matugenSchemeType: "auto"
    property real matugenContrast: 0.0
    property real darkSurfaceTint: 1.0
    property bool pixelModeEnabled: false

    property bool appThemeZenBrowserEnabled: false
    property bool appThemeHeroicEnabled: false
    property bool appThemePapirusEnabled: false
    property bool appThemeTelegramEnabled: false
    property bool appThemeVSCodiumEnabled: false
    property bool appThemeSteamEnabled: false

    property bool dynamicThemeGtkEnabled: true
    property bool dynamicThemeKColorSchemeEnabled: true
    property bool dynamicThemeHyprlandEnabled: true
    property bool dynamicThemeKittyEnabled: true
    property bool dynamicThemeNeovimEnabled: true
    property bool dynamicThemeQtEnabled: true
    property bool dynamicThemeStarshipEnabled: true
    property bool dynamicThemeBtopEnabled: true
    property bool dynamicThemeLazygitEnabled: true
    property bool dynamicThemeSvgAssetsEnabled: true

    function normalizeWallpaperDirectory(value) {
        let dir = String(value || "").trim();
        if (dir === "~")
            return XdgPaths.homeDir;
        if (dir.startsWith("~/"))
            dir = XdgPaths.homeDir + dir.slice(1);
        if (dir.length > 1 && dir.endsWith("/"))
            dir = dir.slice(0, -1);
        return dir;
    }

    function setWallpaperDirectory(value) {
        const dir = normalizeWallpaperDirectory(value);
        if (dir !== "")
            wallpaperDirectory = dir;
    }

    function applyCursor(theme, size) {
        if (XdgPaths.safeTestMode) {
            console.info("Veyra safe test: skipped system cursor changes.");
            return;
        }
        let t = theme !== undefined ? theme : cursorTheme;
        let s = size !== undefined ? size : cursorSize;
        applyCursorProc.command = ["python3", Quickshell.shellDir + "/Scripts/theme/apply_cursor.py", t, s.toString()];
        applyCursorProc.running = false;
        applyCursorProc.running = true;
    }

    function applyFont(font, size) {
        if (XdgPaths.safeTestMode) {
            console.info("Veyra safe test: skipped system font changes.");
            return;
        }
        let f = font !== undefined ? font : fontFamily;
        let s = size !== undefined ? size : Math.round(11 * fontScale);
        applyFontProc.command = ["python3", Quickshell.shellDir + "/Scripts/theme/apply_font.py", f, s.toString()];
        applyFontProc.running = false;
        applyFontProc.running = true;
    }

    function applyDefaults() {
        applyCursor(cfg.cursorTheme, cfg.cursorSize);
        applyFont(cfg.fontFamily, Math.round(11 * cfg.fontScale));
    }

    function writeToPrefs(data) {
        data.wallpaperDirectory = cfg.wallpaperDirectory;
        data.animatedWallpaperPlayback = cfg.animatedWallpaperPlayback;
        data.pauseDesktopWhenCovered = cfg.pauseDesktopWhenCovered;
        data.fontFamily = cfg.fontFamily;
        data.fontScale = cfg.fontScale;
        data.cursorTheme = cfg.cursorTheme;
        data.cursorSize = cfg.cursorSize;
        data.appThemeZenBrowserEnabled = cfg.appThemeZenBrowserEnabled;
        data.appThemeHeroicEnabled = cfg.appThemeHeroicEnabled;
        data.appThemePapirusEnabled = cfg.appThemePapirusEnabled;
        data.appThemeTelegramEnabled = cfg.appThemeTelegramEnabled;
        data.appThemeVSCodiumEnabled = cfg.appThemeVSCodiumEnabled;
        data.appThemeSteamEnabled = cfg.appThemeSteamEnabled;
        data.dynamicThemeGtkEnabled = cfg.dynamicThemeGtkEnabled;
        data.dynamicThemeKColorSchemeEnabled = cfg.dynamicThemeKColorSchemeEnabled;
        data.dynamicThemeHyprlandEnabled = cfg.dynamicThemeHyprlandEnabled;
        data.dynamicThemeKittyEnabled = cfg.dynamicThemeKittyEnabled;
        data.dynamicThemeNeovimEnabled = cfg.dynamicThemeNeovimEnabled;
        data.dynamicThemeQtEnabled = cfg.dynamicThemeQtEnabled;
        data.dynamicThemeStarshipEnabled = cfg.dynamicThemeStarshipEnabled;
        data.dynamicThemeBtopEnabled = cfg.dynamicThemeBtopEnabled;
        data.dynamicThemeLazygitEnabled = cfg.dynamicThemeLazygitEnabled;
        data.dynamicThemeSvgAssetsEnabled = cfg.dynamicThemeSvgAssetsEnabled;
        data.matugenSchemeType = cfg.matugenSchemeType;
        data.matugenContrast = cfg.matugenContrast;
        data.darkSurfaceTint = cfg.darkSurfaceTint;
        data.pixelModeEnabled = cfg.pixelModeEnabled;
    }

    function loadFromPrefs(prefs) {
        if (typeof prefs.wallpaperDirectory === "string" && prefs.wallpaperDirectory.trim() !== "")
            cfg.setWallpaperDirectory(prefs.wallpaperDirectory);
        if (prefs.animatedWallpaperPlayback !== undefined)
            cfg.animatedWallpaperPlayback = Boolean(prefs.animatedWallpaperPlayback);
        if (prefs.pauseDesktopWhenCovered !== undefined)
            cfg.pauseDesktopWhenCovered = Boolean(prefs.pauseDesktopWhenCovered);
        if (prefs.fontFamily !== undefined)
            cfg.fontFamily = prefs.fontFamily;
        if (prefs.fontScale !== undefined)
            cfg.fontScale = prefs.fontScale;
        if (prefs.cursorTheme !== undefined)
            cfg.cursorTheme = prefs.cursorTheme;
        if (prefs.cursorSize !== undefined)
            cfg.cursorSize = prefs.cursorSize;

        applyCursor(cfg.cursorTheme, cfg.cursorSize);
        applyFont(cfg.fontFamily, Math.round(11 * cfg.fontScale));

        if (prefs.appThemeZenBrowserEnabled !== undefined)
            cfg.appThemeZenBrowserEnabled = prefs.appThemeZenBrowserEnabled;
        if (prefs.appThemeHeroicEnabled !== undefined)
            cfg.appThemeHeroicEnabled = prefs.appThemeHeroicEnabled;
        if (prefs.appThemePapirusEnabled !== undefined)
            cfg.appThemePapirusEnabled = prefs.appThemePapirusEnabled;
        if (prefs.appThemeTelegramEnabled !== undefined)
            cfg.appThemeTelegramEnabled = prefs.appThemeTelegramEnabled;
        if (prefs.appThemeVSCodiumEnabled !== undefined)
            cfg.appThemeVSCodiumEnabled = prefs.appThemeVSCodiumEnabled;
        if (prefs.appThemeSteamEnabled !== undefined)
            cfg.appThemeSteamEnabled = prefs.appThemeSteamEnabled;
        if (prefs.dynamicThemeGtkEnabled !== undefined)
            cfg.dynamicThemeGtkEnabled = prefs.dynamicThemeGtkEnabled;
        if (prefs.dynamicThemeKColorSchemeEnabled !== undefined)
            cfg.dynamicThemeKColorSchemeEnabled = prefs.dynamicThemeKColorSchemeEnabled;
        if (prefs.dynamicThemeHyprlandEnabled !== undefined)
            cfg.dynamicThemeHyprlandEnabled = prefs.dynamicThemeHyprlandEnabled;
        if (prefs.dynamicThemeKittyEnabled !== undefined)
            cfg.dynamicThemeKittyEnabled = prefs.dynamicThemeKittyEnabled;
        if (prefs.dynamicThemeNeovimEnabled !== undefined)
            cfg.dynamicThemeNeovimEnabled = prefs.dynamicThemeNeovimEnabled;
        if (prefs.dynamicThemeQtEnabled !== undefined)
            cfg.dynamicThemeQtEnabled = prefs.dynamicThemeQtEnabled;
        if (prefs.dynamicThemeStarshipEnabled !== undefined)
            cfg.dynamicThemeStarshipEnabled = prefs.dynamicThemeStarshipEnabled;
        if (prefs.dynamicThemeBtopEnabled !== undefined)
            cfg.dynamicThemeBtopEnabled = prefs.dynamicThemeBtopEnabled;
        if (prefs.dynamicThemeLazygitEnabled !== undefined)
            cfg.dynamicThemeLazygitEnabled = prefs.dynamicThemeLazygitEnabled;
        if (prefs.dynamicThemeSvgAssetsEnabled !== undefined)
            cfg.dynamicThemeSvgAssetsEnabled = prefs.dynamicThemeSvgAssetsEnabled;
        if (typeof prefs.matugenSchemeType === "string" && prefs.matugenSchemeType.trim() !== "")
            cfg.matugenSchemeType = prefs.matugenSchemeType.trim();
        if (prefs.matugenContrast !== undefined && isFinite(Number(prefs.matugenContrast)))
            cfg.matugenContrast = Math.max(-1.0, Math.min(1.0, Number(prefs.matugenContrast)));
        if (prefs.darkSurfaceTint !== undefined && isFinite(Number(prefs.darkSurfaceTint)))
            cfg.darkSurfaceTint = Math.max(0.0, Math.min(2.0, Number(prefs.darkSurfaceTint)));
        if (prefs.pixelModeEnabled !== undefined)
            cfg.pixelModeEnabled = Boolean(prefs.pixelModeEnabled);
    }

    onWallpaperDirectoryChanged: { if (loaded) dirty(); }
    onAnimatedWallpaperPlaybackChanged: { if (loaded) dirty(); }
    onPauseDesktopWhenCoveredChanged: { if (loaded) dirty(); }
    onMatugenSchemeTypeChanged: { if (loaded) dirty(); }
    onMatugenContrastChanged: { if (loaded) dirty(); }
    onDarkSurfaceTintChanged: { if (loaded) dirty(); }
    onPixelModeEnabledChanged: {
        if (loaded) {
            dirty();
            if (dynamicThemeGtkEnabled && !XdgPaths.safeTestMode)
                pixelGtkRefreshTimer.restart();
        }
    }
    onFontFamilyChanged: {
        if (loaded) {
            dirty();
            applyFont(fontFamily, Math.round(11 * fontScale));
        }
    }
    onFontScaleChanged: {
        if (loaded) {
            dirty();
            applyFont(fontFamily, Math.round(11 * fontScale));
        }
    }
    onCursorThemeChanged: {
        if (loaded) {
            dirty();
            applyCursor(cursorTheme, cursorSize);
        }
    }
    onCursorSizeChanged: {
        if (loaded) {
            dirty();
            applyCursor(cursorTheme, cursorSize);
        }
    }
    onAppThemeZenBrowserEnabledChanged: { if (loaded) dirty(); }
    onAppThemeHeroicEnabledChanged: { if (loaded) dirty(); }
    onAppThemePapirusEnabledChanged: { if (loaded) dirty(); }
    onAppThemeTelegramEnabledChanged: { if (loaded) dirty(); }
    onAppThemeVSCodiumEnabledChanged: { if (loaded) dirty(); }
    onAppThemeSteamEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeGtkEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeKColorSchemeEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeHyprlandEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeKittyEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeNeovimEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeQtEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeStarshipEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeBtopEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeLazygitEnabledChanged: { if (loaded) dirty(); }
    onDynamicThemeSvgAssetsEnabledChanged: { if (loaded) dirty(); }

    Timer {
        id: pixelGtkRefreshTimer

        interval: 300
        repeat: false
        onTriggered: {
            if (cfg.dynamicThemeGtkEnabled && !XdgPaths.safeTestMode && !pixelGtkRefreshProc.running)
                pixelGtkRefreshProc.running = true;
        }
    }

    Process {
        id: pixelGtkRefreshProc

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/apply_theme.py"]
    }

    Process {
        id: applyCursorProc
    }

    Process {
        id: applyFontProc
    }
}
