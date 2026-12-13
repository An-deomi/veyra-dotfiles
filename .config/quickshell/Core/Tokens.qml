import QtQuick
import qs.Core
import qs.Core.Services
pragma Singleton

// Pure read-only design tokens backed by Theme, Constants, and SettingsService.
QtObject {
    id: root

    // Surfaces & semantic colors
    readonly property color surface0: Theme.opaqueBg
    readonly property color surface1: Theme.bgSecondary
    readonly property color surface2: Theme.bgTertiary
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
    readonly property color dangerTint: Qt.rgba(danger.r, danger.g, danger.b, Theme.isDark ? 0.16 : 0.12)
    readonly property color dangerBorder: Qt.rgba(danger.r, danger.g, danger.b, Theme.isDark ? 0.45 : 0.35)
    readonly property color focusRing: Theme.accent
    readonly property color shadow: Theme.shadow

    // Radii
    readonly property int radiusXs: 4
    readonly property int radiusSm: 8
    readonly property int radiusMd: 12
    readonly property int radiusLg: 16
    readonly property int radiusXl: 22
    readonly property int radiusPill: 9999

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
}
