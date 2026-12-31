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
    clip: false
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
        && !SystemInfoService.ecoVisualsActive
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
    readonly property real smoothShoulderR: (root.attachedTop && !Tokens.pixelMode) ? Math.max(0, Math.min(10, root.height * 0.35)) : 0
    readonly property int pixelShoulderStep: 2
    readonly property real attachedOutsetX: root.attachedTop ? (Tokens.pixelMode ? 4 : root.smoothShoulderR) : 0
    readonly property real attachedBottomRadius: Math.max(0, Math.min(root.radius, root.width / 2, root.height * 0.45))
    readonly property string attachedBorderPath: {
        const w = root.width;
        const h = root.height;
        const bw = root.effectiveBorderWidth;
        if (bw <= 0 || w <= bw || h <= bw)
            return "";
        const inset = bw / 2;
        const xL = root.attachedOutsetX;
        const xR = xL + w;
        const s = root.smoothShoulderR;
        const r = root.attachedBottomRadius;
        const rb = Math.max(0, r - inset);
        if (s <= 0.1) {
            if (rb <= 0.1)
                return `M ${xL + inset} 0 L ${xL + inset} ${h - inset} L ${xR - inset} ${h - inset} L ${xR - inset} 0`;
            return `M ${xL + inset} 0 L ${xL + inset} ${h - r} A ${rb} ${rb} 0 0 0 ${xL + r} ${h - inset} L ${xR - r} ${h - inset} A ${rb} ${rb} 0 0 0 ${xR - inset} ${h - r} L ${xR - inset} 0`;
        }
        const sIn = s + inset;
        const dx = Math.sqrt(2 * s * inset + inset * inset);
        const startX = xL - s + dx;
        const endX = xR + s - dx;
        if (rb <= 0.1)
            return `M ${startX} 0 A ${sIn} ${sIn} 0 0 1 ${xL + inset} ${s} L ${xL + inset} ${h - inset} L ${xR - inset} ${h - inset} L ${xR - inset} ${s} A ${sIn} ${sIn} 0 0 1 ${endX} 0`;
        return `M ${startX} 0 A ${sIn} ${sIn} 0 0 1 ${xL + inset} ${s} L ${xL + inset} ${h - r} A ${rb} ${rb} 0 0 0 ${xL + r} ${h - inset} L ${xR - r} ${h - inset} A ${rb} ${rb} 0 0 0 ${xR - inset} ${h - r} L ${xR - inset} ${s} A ${sIn} ${sIn} 0 0 1 ${endX} 0`;
    }
    readonly property string pixelAttachedFillPath: {
        const W = Math.round(root.width);
        const H = Math.round(root.height);
        if (W <= 0 || H <= 0)
            return "";
        const xL = 4;
        const xR = xL + W;
        const sh = root.pixelShoulderStep;
        const stepped = W >= 12 && H >= 10;
        if (stepped)
            return `M ${xL - sh} 0 L ${xR + sh} 0 L ${xR + sh} 3 L ${xR} 3 L ${xR} ${H - 4} L ${xR - 2} ${H - 4} L ${xR - 2} ${H - 2} L ${xR - 4} ${H - 2} L ${xR - 4} ${H} L ${xL + 4} ${H} L ${xL + 4} ${H - 2} L ${xL + 2} ${H - 2} L ${xL + 2} ${H - 4} L ${xL} ${H - 4} L ${xL} 3 L ${xL - sh} 3 Z`;
        return `M ${xL - sh} 0 L ${xR + sh} 0 L ${xR + sh} 3 L ${xR} 3 L ${xR} ${H} L ${xL} ${H} L ${xL} 3 L ${xL - sh} 3 Z`;
    }
    readonly property string pixelAttachedBorderPath: {
        const W = Math.round(root.width);
        const H = Math.round(root.height);
        if (W < 4 || H < 4)
            return "";
        const xL = 4;
        const xR = xL + W;
        const stepped = W >= 12 && H >= 10;
        if (stepped)
            return `M ${xL - 1} 0 L ${xL - 1} 2 L ${xL + 1} 2 L ${xL + 1} ${H - 5} L ${xL + 3} ${H - 5} L ${xL + 3} ${H - 3} L ${xL + 5} ${H - 3} L ${xL + 5} ${H - 1} L ${xR - 5} ${H - 1} L ${xR - 5} ${H - 3} L ${xR - 3} ${H - 3} L ${xR - 3} ${H - 5} L ${xR - 1} ${H - 5} L ${xR - 1} 2 L ${xR + 1} 2 L ${xR + 1} 0`;
        return `M ${xL - 1} 0 L ${xL - 1} 2 L ${xL + 1} 2 L ${xL + 1} ${H - 1} L ${xR - 1} ${H - 1} L ${xR - 1} 2 L ${xR + 1} 2 L ${xR + 1} 0`;
    }
    readonly property string pixelAttachedShadowPath: {
        const W = Math.round(root.width);
        const H = Math.round(root.height);
        if (W <= 0 || H <= 0)
            return "";
        const xL = 4;
        const xR = xL + W;
        const stepped = W >= 12 && H >= 10;
        if (stepped)
            return `M ${xL} ${H - 4} L ${xL + 2} ${H - 4} L ${xL + 2} ${H - 2} L ${xL} ${H - 2} Z M ${xL + 2} ${H - 2} L ${xL + 4} ${H - 2} L ${xL + 4} ${H} L ${xL + 2} ${H} Z M ${xL + 4} ${H} L ${xR - 4} ${H} L ${xR - 4} ${H + 2} L ${xL + 4} ${H + 2} Z M ${xR - 4} ${H - 2} L ${xR - 2} ${H - 2} L ${xR - 2} ${H} L ${xR - 4} ${H} Z M ${xR - 2} ${H - 4} L ${xR} ${H - 4} L ${xR} ${H - 2} L ${xR - 2} ${H - 2} Z`;
        return `M ${xL} ${H} L ${xR} ${H} L ${xR} ${H + 2} L ${xL} ${H + 2} Z`;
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
                            const r = Math.max(0, Math.min(root.radius, w / 2, root.attachedTop ? h * 0.45 : h / 2));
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

    // Crisp 2px hard stepped shadow below Pixel Attached tab
    Loader {
        id: pixelAttachedShadowLoader

        x: -root.attachedOutsetX
        y: 0
        width: root.width + root.attachedOutsetX * 2
        height: root.height + 2
        active: root.showHardShadow && Tokens.pixelMode && root.attachedTop

        sourceComponent: Component {
            Shape {
                antialiasing: false
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: Tokens.hardShadowColor

                    PathSvg {
                        path: root.pixelAttachedShadowPath
                    }
                }
            }
        }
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

        x: -root.attachedOutsetX
        y: 0
        width: root.width + root.attachedOutsetX * 2
        height: root.height
        active: root.attachedTop

        sourceComponent: Component {
            Shape {
                id: attachedFillShape

                opacity: root.surfaceOpacity
                antialiasing: !Tokens.pixelMode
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
                            if (Tokens.pixelMode)
                                return root.pixelAttachedFillPath;
                            const w = root.width;
                            const h = root.height;
                            if (w <= 0 || h <= 0)
                                return "";
                            const xL = root.attachedOutsetX;
                            const xR = xL + w;
                            const s = root.smoothShoulderR;
                            const r = root.attachedBottomRadius;
                            if (s <= 0.1 && r <= 0.1)
                                return `M ${xL} 0 L ${xR} 0 L ${xR} ${h} L ${xL} ${h} Z`;
                            if (s <= 0.1)
                                return `M ${xL} 0 L ${xR} 0 L ${xR} ${h - r} A ${r} ${r} 0 0 1 ${xR - r} ${h} L ${xL + r} ${h} A ${r} ${r} 0 0 1 ${xL} ${h - r} Z`;
                            if (r <= 0.1)
                                return `M ${xL - s} 0 L ${xR + s} 0 A ${s} ${s} 0 0 0 ${xR} ${s} L ${xR} ${h} L ${xL} ${h} L ${xL} ${s} A ${s} ${s} 0 0 0 ${xL - s} 0 Z`;
                            return `M ${xL - s} 0 L ${xR + s} 0 A ${s} ${s} 0 0 0 ${xR} ${s} L ${xR} ${h - r} A ${r} ${r} 0 0 1 ${xR - r} ${h} L ${xL + r} ${h} A ${r} ${r} 0 0 1 ${xL} ${h - r} L ${xL} ${s} A ${s} ${s} 0 0 0 ${xL - s} 0 Z`;
                        }
                    }
                }
            }
        }
    }

    // Attached top-edge solid U-shaped outline (left, bottom, right only)
    Loader {
        id: attachedSolidBorderLoader

        x: -root.attachedOutsetX
        y: 0
        width: root.width + root.attachedOutsetX * 2
        height: root.height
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

        x: -root.attachedOutsetX
        y: 0
        width: root.width + root.attachedOutsetX * 2
        height: root.height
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

    // Open-top stepped pixel HUD tab outline (Pixel Attached mode)
    Loader {
        id: pixelAttachedBorderLoader

        x: -root.attachedOutsetX
        y: 0
        width: root.width + root.attachedOutsetX * 2
        height: root.height
        z: 5
        active: Tokens.pixelMode && root.attachedTop

        sourceComponent: Component {
            Shape {
                visible: root.pixelAttachedBorderPath !== ""
                antialiasing: false
                preferredRendererType: Shape.CurveRenderer

                ShapePath {
                    strokeWidth: 2
                    strokeColor: Theme.accent
                    fillColor: "transparent"
                    joinStyle: ShapePath.MiterJoin
                    capStyle: ShapePath.FlatCap

                    PathSvg {
                        path: root.pixelAttachedBorderPath
                    }
                }
            }
        }
    }

    LazyLoader {
        id: pixelBorderLoader

        active: Tokens.pixelMode && !root.attachedTop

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
