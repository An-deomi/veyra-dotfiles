import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: true
    // Lets IslandBar draw one continuous surface while the island is idle.
    property real surfaceOpacity: SettingsService.islandBackdropBlur ? SettingsService.islandBackgroundOpacity : 1
    property real radius: height / 2
    readonly property bool useGradientBorder: SettingsService.islandBorderEnabled && SettingsService.islandBorderColorMode === "gradient"
    property real borderAngle: 0.785398
    default property alias content: contentSlot.data

    NumberAnimation on borderAngle {
        from: 0
        to: Math.PI * 2
        duration: Math.max(1500, SettingsService.hyprAnimBorderSpeed * 90)
        loops: Animation.Infinite
        running: root.useGradientBorder
            && SettingsService.hyprAnimBorderSpin
            && HyprlandService.enableAnimations
            && !DisplayProfileService.gameModeActive
            && (SystemInfoService.effectivePowerProfile !== "power-saver")
    }

    ThemedShadow {
        anchors.fill: parent
        radius: root.radius
        respectHyprland: false
        active: root.enableShadow && SettingsService.islandShadowEnabled && !DisplayProfileService.gameModeActive && (SystemInfoService.effectivePowerProfile !== "power-saver")
        opacity: SettingsService.islandShadowStrength / 100
        visible: active && opacity > 0.001
    }

    Rectangle {
        id: shape

        anchors.fill: parent
        anchors.margins: root.useGradientBorder ? 1 : 0
        radius: Math.max(0, root.radius - anchors.margins)
        color: Theme.opaqueBg
        opacity: root.surfaceOpacity
        border.width: (SettingsService.islandBorderEnabled && !root.useGradientBorder) ? SettingsService.islandBorderWidth : 0
        border.color: SettingsService.islandBorderColorMode === "subtle" ? Theme.border : Theme.accent
        antialiasing: true

        Behavior on color {
            ColorAnimation {
                duration: Constants.animNormal
            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }

        }

        Behavior on border.color {
            ColorAnimation {
                duration: Constants.animNormal
            }
        }

        Behavior on border.width {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }
        }

    }

    Shape {
        id: gradientBorderShape

        readonly property real bw: root.useGradientBorder ? SettingsService.islandBorderWidth : 0
        readonly property real cx: width / 2
        readonly property real cy: height / 2
        readonly property real dx: Math.cos(root.borderAngle) * cx
        readonly property real dy: Math.sin(root.borderAngle) * cy

        anchors.fill: parent
        visible: root.useGradientBorder && bw > 0
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeWidth: gradientBorderShape.bw
            strokeColor: "transparent"
            fillColor: "transparent"
            joinStyle: ShapePath.RoundJoin

            strokeGradient: LinearGradient {
                x1: gradientBorderShape.cx - gradientBorderShape.dx
                y1: gradientBorderShape.cy - gradientBorderShape.dy
                x2: gradientBorderShape.cx + gradientBorderShape.dx
                y2: gradientBorderShape.cy + gradientBorderShape.dy

                GradientStop {
                    position: 0.0
                    color: Theme.accent
                }

                GradientStop {
                    position: 1.0
                    color: Theme.accentComplementary
                }
            }

            PathSvg {
                path: {
                    const w = gradientBorderShape.width;
                    const h = gradientBorderShape.height;
                    const bw = gradientBorderShape.bw;
                    const inset = bw / 2;
                    const innerW = w - bw;
                    const innerH = h - bw;
                    if (bw <= 0 || innerW <= 0 || innerH <= 0)
                        return "";
                    const x0 = inset;
                    const y0 = inset;
                    const x1 = inset + innerW;
                    const y1 = inset + innerH;
                    const r = Math.max(0, Math.min(root.radius - inset, innerW / 2, innerH / 2));
                    if (r <= 0.1)
                        return `M ${x0} ${y0} L ${x1} ${y0} L ${x1} ${y1} L ${x0} ${y1} Z`;
                    return `M ${x0 + r} ${y0} L ${x1 - r} ${y0} A ${r} ${r} 0 0 1 ${x1} ${y0 + r} L ${x1} ${y1 - r} A ${r} ${r} 0 0 1 ${x1 - r} ${y1} L ${x0 + r} ${y1} A ${r} ${r} 0 0 1 ${x0} ${y1 - r} L ${x0} ${y0 + r} A ${r} ${r} 0 0 1 ${x0 + r} ${y0} Z`;
                }
            }
        }
    }

    Item {
        id: contentSlot

        anchors.fill: parent
    }

}
