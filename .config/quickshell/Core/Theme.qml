import QtQuick
import qs.Core.Services
pragma Singleton

// Thin backward-compatible theme facade backed by ThemeService.
// Pure design tokens live in Core/Tokens.qml.
QtObject {
    id: root

    readonly property var themes: ThemeService.themes
    readonly property string currentScheme: ThemeService.currentScheme
    readonly property real bgOpacity: ThemeService.bgOpacity
    readonly property color _rawBg: ThemeService._rawBg
    readonly property color opaqueBg: ThemeService.opaqueBg
    readonly property color bg: ThemeService.bg
    readonly property bool isDark: ThemeService.isDark
    readonly property color overlayBase: ThemeService.overlayBase
    readonly property color bgSecondary: ThemeService.bgSecondary
    readonly property color bgTertiary: ThemeService.bgTertiary
    readonly property color bgAccent: ThemeService.bgAccent
    readonly property color bgAccentComplementary: ThemeService.bgAccentComplementary
    readonly property color fg: ThemeService.fg
    readonly property color muted: ThemeService.muted
    readonly property color border: ThemeService.border
    readonly property color accent: ThemeService.accent
    readonly property color accentComplementary: ThemeService.accentComplementary
    readonly property color shadow: ThemeService.shadow
    readonly property bool wallpaperIsDark: ThemeService.wallpaperIsDark
    readonly property var wallpaperColors: ThemeService.wallpaperColors

    property bool generateFromWallpaper: false

    onGenerateFromWallpaperChanged: {
        if (ThemeService.generateFromWallpaper !== generateFromWallpaper)
            ThemeService.generateFromWallpaper = generateFromWallpaper;
    }

    Component.onCompleted: generateFromWallpaper = ThemeService.generateFromWallpaper

    property Connections _serviceConn: Connections {
        target: ThemeService

        function onGenerateFromWallpaperChanged() {
            if (root.generateFromWallpaper !== ThemeService.generateFromWallpaper)
                root.generateFromWallpaper = ThemeService.generateFromWallpaper;
        }

        function onThemeApplied() {
            root.themeApplied();
        }
    }

    signal themeApplied()

    function reapplyExternalThemes() {
        ThemeService.reapplyExternalThemes();
    }

    function applyScheme(scheme) {
        ThemeService.applyScheme(scheme);
    }

    function applyWallpaperTheme(isDark) {
        ThemeService.applyWallpaperTheme(isDark);
    }

    function saveScheme() {
        ThemeService.saveScheme();
    }

    function generateTheme(wallpaperPath) {
        ThemeService.generateTheme(wallpaperPath);
    }

    function loadScheme() {
        ThemeService.loadScheme();
    }
}
