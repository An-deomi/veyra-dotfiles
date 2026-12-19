import QtQuick
import qs.Core
import qs.Core.Services
pragma Singleton

// Pure read-only design tokens backed by Theme, Constants, and SettingsService.
QtObject {
    id: root

    // Surfaces & semantic colors (opaque blends so hard-offset shadows never bleed through)
    readonly property color surface0: Theme.opaqueBg
    readonly property color surface1: {
        const w = Theme.isDark ? 0.12 : 0.08;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + Theme.overlayBase.r * w,
            Theme.opaqueBg.g * (1 - w) + Theme.overlayBase.g * w,
            Theme.opaqueBg.b * (1 - w) + Theme.overlayBase.b * w,
            1.0
        );
    }
    readonly property color surface2: {
        const w = Theme.isDark ? 0.18 : 0.14;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + Theme.overlayBase.r * w,
            Theme.opaqueBg.g * (1 - w) + Theme.overlayBase.g * w,
            Theme.opaqueBg.b * (1 - w) + Theme.overlayBase.b * w,
            1.0
        );
    }
    readonly property color surfaceGlass: Theme.bg
    readonly property color surfaceAccent: Theme.bgAccent
    readonly property color surfaceAccentComplementary: Theme.bgAccentComplementary
    readonly property color borderSubtle: Theme.border
    readonly property color borderStrong: Theme.isDark
        ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.22)
        : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.32)
    readonly property color textPrimary: Theme.fg
    readonly property color textMuted: Theme.muted
    readonly property color accent: Theme.accent
    readonly property color accentComplementary: Theme.accentComplementary
    readonly property color danger: Theme.isDark ? "#f38ba8" : "#d20f39"
    readonly property color dangerTint: {
        const w = Theme.isDark ? 0.20 : 0.14;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + danger.r * w,
            Theme.opaqueBg.g * (1 - w) + danger.g * w,
            Theme.opaqueBg.b * (1 - w) + danger.b * w,
            1.0
        );
    }
    readonly property color surfaceDangerStrong: {
        const w = Theme.isDark ? 0.32 : 0.24;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + danger.r * w,
            Theme.opaqueBg.g * (1 - w) + danger.g * w,
            Theme.opaqueBg.b * (1 - w) + danger.b * w,
            1.0
        );
    }
    readonly property color dangerBorder: Qt.rgba(danger.r, danger.g, danger.b, Theme.isDark ? 0.45 : 0.35)
    readonly property color focusRing: Theme.accent
    readonly property color shadow: Theme.shadow

    // Pixel UI mode & crisp display font (used only for clocks, badges, and headers)
    readonly property bool pixelMode: SettingsService.pixelModeEnabled
    readonly property string pixelDisplayFontFamily: {
        const families = Qt.fontFamilies();
        const preferred = [
            "Departure Mono",
            "Silkscreen",
            "Press Start 2P",
            "VT323",
            "Pixelify Sans",
            "Terminus",
            "JetBrainsMono Nerd Font Mono",
            "JetBrainsMono Nerd Font",
            "monospace"
        ];
        for (let i = 0; i < preferred.length; i++) {
            if (families.indexOf(preferred[i]) !== -1)
                return preferred[i];
        }
        return Constants.fontFamily;
    }
    readonly property string displayFontFamily: pixelMode ? pixelDisplayFontFamily : Constants.fontFamily

    // Radii
    readonly property int radiusXs: pixelMode ? 0 : 4
    readonly property int radiusSm: pixelMode ? 0 : 8
    readonly property int radiusMd: pixelMode ? 0 : 12
    readonly property int radiusLg: pixelMode ? 0 : 16
    readonly property int radiusXl: pixelMode ? 0 : 22
    readonly property int radiusPill: pixelMode ? 0 : 9999

    // Spacing scale
    readonly property int space3Xs: Constants.size3Xs
    readonly property int space2Xs: Constants.size2Xs
    readonly property int spaceXs: Constants.sizeXs
    readonly property int spaceSm: Constants.sizeSm
    readonly property int spaceMd: Constants.sizeMd
    readonly property int spaceLg: Constants.sizeLg
    readonly property int spaceXl: Constants.sizeXl
    readonly property int space2Xl: Constants.size2Xl
    readonly property int space3Xl: Constants.size3Xl

    // Typography scale
    readonly property string fontFamily: Constants.fontFamily
    readonly property int fontDisplay: Math.round(28 * SettingsService.fontScale)
    readonly property int fontTitle: Math.round(18 * SettingsService.fontScale)
    readonly property int fontBody: Math.round(14 * SettingsService.fontScale)
    readonly property int fontCaption: Math.round(12 * SettingsService.fontScale)
    readonly property int fontMicro: Math.round(10 * SettingsService.fontScale)

    // Motion durations & spring parameters
    readonly property real durationFactor: Constants.durationFactor
    readonly property int animUltraFast: Constants.animUltraFast
    readonly property int animFast: Constants.animFast
    readonly property int animNormal: Constants.animNormal
    readonly property int animSlow: Constants.animSlow
    readonly property real springStiffness: 260
    readonly property real springDamping: 0.85
    readonly property real springMass: 1.0

    // Neo-Cartoon styling (100% Matugen / Theme driven)
    readonly property int outlineWidth: 2
    readonly property color outlineActive: Theme.accent
    readonly property color outlineSubtle: Theme.isDark
        ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.22)
        : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.28)
    readonly property color outlineStrong: Theme.isDark
        ? Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.36)
        : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.42)
    readonly property color outlineContrast: Theme.isDark
        ? Qt.rgba(0, 0, 0, 0.78)
        : Qt.rgba(Theme.fg.r, Theme.fg.g, Theme.fg.b, 0.72)
    readonly property int buttonShadowOffset: 3
    readonly property int cardShadowOffset: 4
    readonly property int pressShiftY: 2
    readonly property color hardShadowColor: Qt.rgba(0, 0, 0, 0.72)
    readonly property color cardShadowColor: hardShadowColor
    readonly property color surfaceAccentWarm: {
        const w = Theme.isDark ? 0.22 : 0.18;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + Theme.accent.r * w,
            Theme.opaqueBg.g * (1 - w) + Theme.accent.g * w,
            Theme.opaqueBg.b * (1 - w) + Theme.accent.b * w,
            1.0
        );
    }
    readonly property color surfaceAccentStrong: {
        const w = Theme.isDark ? 0.34 : 0.28;
        return Qt.rgba(
            Theme.opaqueBg.r * (1 - w) + Theme.accent.r * w,
            Theme.opaqueBg.g * (1 - w) + Theme.accent.g * w,
            Theme.opaqueBg.b * (1 - w) + Theme.accent.b * w,
            1.0
        );
    }
    readonly property real pressScale: 0.96
    readonly property int pressDuration: Math.round(80 * durationFactor)
}
