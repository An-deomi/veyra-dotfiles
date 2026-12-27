import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property bool enableShadow: true
    property bool activeOutline: false
    property bool attachedTop: SettingsService.barIslandMode && SettingsService.islandAttachment === "attached"
    // Lets IslandBar draw one continuous surface while the island is idle.
    property real surfaceOpacity: SettingsService.islandBackdropBlur ? SettingsService.islandBackgroundOpacity : 1
    property real radius: height / 2
    readonly property int shadowOffset: Tokens.buttonShadowOffset
    readonly property bool useGradientBorder: SettingsService.islandBorderEnabled && SettingsService.islandBorderColorMode === "gradient"
    readonly property bool ecoVisualsMax: SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max"
    readonly property bool spinBorderActive: root.visible
        && !Tokens.pixelMode
        && root.useGradientBorder
        && SettingsService.hyprAnimBorderSpin
        && HyprlandService.enableAnimations
        && !DisplayProfileService.gameModeActive
        && !HyprlandService.isTrueFullscreen
        && !AppState.screenLocked
        && !root.ecoVisualsMax
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
    readonly property real effectiveBorderWidth: SettingsService.islandBorderEnabled
        ? Math.max(Tokens.outlineWidth, SettingsService.islandBorderWidth)
        : Tokens.outlineWidth
    readonly property color effectiveBorderColor: root.activeOutline
        ? Tokens.outlineActive
        : (SettingsService.islandBorderEnabled
            ? (SettingsService.islandBorderColorMode === "subtle" ? Tokens.outlineSubtle : Tokens.outlineActive)
            : Tokens.outlineSubtle)
    readonly property bool showHardShadow: root.enableShadow
        && SettingsService.islandShadowEnabled
        && !DisplayProfileService.gameModeActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
    readonly property string attachedBorderPath: {
        const w = root.width;
        const h = root.height;
        const bw = root.effectiveBorderWidth;
        if (bw <= 0 || w <= bw || h <= bw)
            return "";
        const inset = bw / 2;
        const r = Math.max(0, Math.min(root.radius, w / 2, h));
        const rb = Math.max(0, r - inset);
        if (rb <= 0.1)
            return `M ${inset} 0 L ${inset} ${h - inset} L ${w - inset} ${h - inset} L ${w - inset} 0`;
        return `M ${inset} 0 L ${inset} ${h - r} A ${rb} ${rb} 0 0 0 ${r} ${h - inset} L ${w - r} ${h - inset} A ${rb} ${rb} 0 0 0 ${w - inset} ${h - r} L ${w - inset} 0`;
    }
    property real borderAngle: 0.785398
    default property alias content: contentSlot.data

    Timer {
        id: borderSpinTimer

        interval: 150
        repeat: true
        running: root.spinBorderActive
        onTriggered: {
            const periodMs = Math.max(1500, SettingsService.hyprAnimBorderSpeed * 90);
            const step = (Math.PI * 2) * (150 / periodMs);
            root.borderAngle = (root.borderAngle + step) % (Math.PI * 2);
        }
    }

    // Solid Neo-Cartoon hard-offset crescent below the pill (zero blur shader, zero bleed-through)
    Loader {
        id: hardShadowLoader

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: parent.height + root.shadowOffset
        active: root.showHardShadow && !Tokens.pixelMode

        sourceComponent: Component {
            Shape {
                id: hardShadowShape

                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: Tokens.hardShadowColor

                    PathSvg {
                        path: {
                            const w = root.width;
                            const h = root.height;
                            const dy = root.shadowOffset;
                            if (w <= 0 || h <= 0 || dy <= 0)
                                return "";
                            const r = Math.max(0, Math.min(root.radius, w / 2, root.attachedTop ? h : h / 2));
                            if (r <= 0.1)
                                return `M 0 ${h} L 0 ${h + dy} L ${w} ${h + dy} L ${w} ${h} Z`;
                            return `M 0 ${h - r} L 0 ${h - r + dy} A ${r} ${r} 0 0 0 ${r} ${h + dy} L ${w - r} ${h + dy} A ${r} ${r} 0 0 0 ${w} ${h - r + dy} L ${w} ${h - r} A ${r} ${r} 0 0 1 ${w - r} ${h} L ${r} ${h} A ${r} ${r} 0 0 1 0 ${h - r} Z`;
                        }
                    }
                }
            }
        }
    }

    // Crisp pixel hard-offset shadow when Pixel Mode is active
    Rectangle {
        visible: root.showHardShadow && Tokens.pixelMode && !root.attachedTop
        x: 3
        y: 3
        width: parent.width
        height: parent.height
        radius: 0
        color: Tokens.hardShadowColor
    }

    // Floating capsule background & solid 2px outline
    Rectangle {
        id: shape

        visible: !root.attachedTop
        anchors.fill: parent
        anchors.margins: (root.useGradientBorder && !Tokens.pixelMode) ? 1 : 0
        radius: Tokens.pixelMode ? 0 : Math.max(0, root.radius - anchors.margins)
        color: Theme.opaqueBg
        opacity: root.surfaceOpacity
        border.width: Tokens.pixelMode ? 0 : (root.useGradientBorder ? 0 : root.effectiveBorderWidth)
        border.color: root.effectiveBorderColor
        antialiasing: !Tokens.pixelMode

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
                duration: Constants.animFast
            }
        }

        Behavior on border.width {
            NumberAnimation {
                duration: Constants.animFast
                easing.type: Easing.OutCubic
            }
        }
    }

    // Floating gradient border outline
    Loader {
        id: gradientBorderLoader

        anchors.fill: parent
        active: !Tokens.pixelMode && !root.attachedTop && root.useGradientBorder && root.effectiveBorderWidth > 0

        sourceComponent: Component {
            Shape {
                id: gradientBorderShape

                readonly property real bw: root.effectiveBorderWidth
                readonly property real cx: width / 2
                readonly property real cy: height / 2
                readonly property real dx: visible ? Math.cos(root.borderAngle) * cx : 0
                readonly property real dy: visible ? Math.sin(root.borderAngle) * cy : 0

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
        }
    }

    // Attached top-edge flat-top background fill
    Loader {
        id: attachedFillLoader

        anchors.fill: parent
        active: root.attachedTop

        sourceComponent: Component {
            Shape {
                id: attachedFillShape

                opacity: root.surfaceOpacity
                preferredRendererType: Shape.CurveRenderer

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutCubic
                    }
                }

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: Theme.opaqueBg

                    PathSvg {
                        path: {
                            const w = attachedFillShape.width;
                            const h = attachedFillShape.height;
                            if (w <= 0 || h <= 0)
                                return "";
                            const r = Tokens.pixelMode ? 0 : Math.max(0, Math.min(root.radius, w / 2, h));
                            if (r <= 0.1)
                                return `M 0 0 L ${w} 0 L ${w} ${h} L 0 ${h} Z`;
                            return `M 0 0 L ${w} 0 L ${w} ${h - r} A ${r} ${r} 0 0 1 ${w - r} ${h} L ${r} ${h} A ${r} ${r} 0 0 1 0 ${h - r} Z`;
                        }
                    }
                }
            }
        }
    }

    // Attached top-edge solid U-shaped outline (left, bottom, right only)
    Loader {
        id: attachedSolidBorderLoader

        anchors.fill: parent
        active: !Tokens.pixelMode && root.attachedTop && !root.useGradientBorder

        sourceComponent: Component {
            Shape {
                id: attachedSolidBorder

                visible: root.attachedBorderPath !== ""
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: root.effectiveBorderWidth
                    strokeColor: root.effectiveBorderColor
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.FlatCap

                    Behavior on strokeColor {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }

                    PathSvg {
                        path: root.attachedBorderPath
                    }
                }
            }
        }
    }

    // Attached top-edge gradient U-shaped outline
    Loader {
        id: attachedGradientBorderLoader

        anchors.fill: parent
        active: !Tokens.pixelMode && root.attachedTop && root.useGradientBorder

        sourceComponent: Component {
            Shape {
                id: attachedGradientBorder

                readonly property real cx: width / 2
                readonly property real cy: height / 2
                readonly property real dx: visible ? Math.cos(root.borderAngle) * cx : 0
                readonly property real dy: visible ? Math.sin(root.borderAngle) * cy : 0

                visible: root.attachedBorderPath !== ""
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: root.effectiveBorderWidth
                    strokeColor: "transparent"
                    fillColor: "transparent"
                    joinStyle: ShapePath.RoundJoin
                    capStyle: ShapePath.FlatCap

                    strokeGradient: LinearGradient {
                        x1: attachedGradientBorder.cx - attachedGradientBorder.dx
                        y1: attachedGradientBorder.cy - attachedGradientBorder.dy
                        x2: attachedGradientBorder.cx + attachedGradientBorder.dx
                        y2: attachedGradientBorder.cy + attachedGradientBorder.dy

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
                        path: root.attachedBorderPath
                    }
                }
            }
        }
    }

    Item {
        id: contentSlot

        anchors.fill: parent
    }

    LazyLoader {
        id: pixelBorderLoader

        active: Tokens.pixelMode

        component: Component {
            PixelBorderFrame {
                parent: root
                anchors.fill: parent
                z: 5
                tintColor: root.activeOutline
                    ? Theme.accent
                    : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.78)
            }
        }
    }
}
