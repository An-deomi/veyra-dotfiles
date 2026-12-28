import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Services

Item {
    id: root

    property int iconSize: Constants.size2Xl
    property color iconColor: Theme.accent
    property bool hovered: false
    property bool enableIntroAnim: true
    property bool enableIntervalAnim: true
    readonly property int scaledIconSize: Math.round(iconSize * SettingsService.fontScale)

    readonly property bool animationsAllowed: root.visible
        && HyprlandService.enableAnimations
        && !DisplayProfileService.gameModeActive
        && !AppState.screenLocked
        && (SystemInfoService.effectivePowerProfile !== "power-saver")
        && !(SystemInfoService.ecoVisualsActive && SettingsService.autoBatteryEcoLevel === "max")
    readonly property bool intervalAllowed: root.animationsAllowed && root.enableIntervalAnim
    property bool shimmerActive: false
    readonly property bool hoverActive: root.animationsAllowed && root.hovered
    readonly property bool sparkBoosted: root.animationsAllowed && (root.hovered || root.shimmerActive)

    width: scaledIconSize
    height: scaledIconSize
    implicitWidth: scaledIconSize
    implicitHeight: scaledIconSize
    layer.enabled: !Tokens.pixelMode
        && HyprlandService.hyprShadow
        && !DisplayProfileService.gameModeActive
        && (SystemInfoService.effectivePowerProfile !== "power-saver")

    onAnimationsAllowedChanged: {
        if (!root.animationsAllowed) {
            shimmerResetTimer.stop();
            root.shimmerActive = false;
        }
    }

    Item {
        id: markContainer

        anchors.fill: parent
        transformOrigin: Item.Center

        // Smooth Mode: geometric Split-V chevron + subtle back chevron + floating 4-point spark
        Loader {
            id: smoothLoader

            anchors.fill: parent
            active: !Tokens.pixelMode

            sourceComponent: Component {
                Item {
                    id: smoothRoot

                    width: 24
                    height: 24
                    anchors.centerIn: parent
                    scale: root.scaledIconSize / 24

                    Shape {
                        width: 24
                        height: 24
                        preferredRendererType: Shape.CurveRenderer
                        opacity: root.sparkBoosted ? 0.62 : 0.42

                        ShapePath {
                            fillColor: root.iconColor
                            strokeColor: "transparent"
                            strokeWidth: 0

                            PathSvg {
                                path: "M 2.2 8.2 L 5.2 8.2 L 12 17.8 L 18.8 8.2 L 21.8 8.2 L 12 22.0 Z"
                            }
                        }

                        Behavior on opacity {
                            enabled: root.animationsAllowed

                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Shape {
                        width: 24
                        height: 24
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: root.iconColor
                            strokeColor: "transparent"
                            strokeWidth: 0

                            PathSvg {
                                path: "M 3.0 5.0 L 6.8 5.0 L 11.1 13.3 L 11.1 20.2 Z M 21.0 5.0 L 17.2 5.0 L 12.9 13.3 L 12.9 20.2 Z"
                            }
                        }
                    }

                    Item {
                        id: sparkItem

                        width: 0
                        height: 0
                        x: 12
                        y: 7.4 + (root.hoverActive ? -1.5 : 0)
                        scale: root.shimmerActive ? 1.16 : (root.hoverActive ? 1.12 : 1.0)

                        Shape {
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                fillColor: root.sparkBoosted ? Qt.lighter(root.iconColor, 1.48) : root.iconColor
                                strokeColor: "transparent"
                                strokeWidth: 0

                                PathSvg {
                                    path: "M 0 -3.0 Q 0.7 -0.7 2.6 0 Q 0.7 0.7 0 3.0 Q -0.7 0.7 -2.6 0 Q -0.7 -0.7 0 -3.0 Z"
                                }

                                Behavior on fillColor {
                                    enabled: root.animationsAllowed

                                    ColorAnimation {
                                        duration: Constants.animFast
                                    }
                                }
                            }
                        }

                        Behavior on y {
                            enabled: root.animationsAllowed

                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutBack
                            }
                        }

                        Behavior on scale {
                            enabled: root.animationsAllowed

                            NumberAnimation {
                                duration: Constants.animFast
                                easing.type: Easing.OutBack
                            }
                        }
                    }
                }
            }
        }

        // Pixel Mode: razor-sharp integer-snapped 16x16 Split-V + 2x2 diamond spark
        Loader {
            id: pixelLoader

            anchors.fill: parent
            active: Tokens.pixelMode

            sourceComponent: Component {
                Canvas {
                    id: pixelCanvas

                    readonly property color colorKey: root.iconColor
                    readonly property int sizeKey: root.scaledIconSize
                    readonly property bool hoverKey: root.hoverActive
                    readonly property bool boostKey: root.sparkBoosted

                    anchors.fill: parent
                    antialiasing: false
                    smooth: false

                    function repaint() {
                        if (pixelCanvas.available)
                            pixelCanvas.requestPaint();
                    }

                    function cssColor(c) {
                        const r = Math.max(0, Math.min(255, Math.round(c.r * 255)));
                        const g = Math.max(0, Math.min(255, Math.round(c.g * 255)));
                        const b = Math.max(0, Math.min(255, Math.round(c.b * 255)));
                        const a = Math.max(0, Math.min(1, c.a));
                        return "rgba(" + r + "," + g + "," + b + "," + a + ")";
                    }

                    onAvailableChanged: pixelCanvas.repaint()
                    onColorKeyChanged: pixelCanvas.repaint()
                    onSizeKeyChanged: pixelCanvas.repaint()
                    onHoverKeyChanged: pixelCanvas.repaint()
                    onBoostKeyChanged: pixelCanvas.repaint()

                    onPaint: {
                        const w = Math.floor(pixelCanvas.width);
                        const h = Math.floor(pixelCanvas.height);
                        if (w <= 0 || h <= 0)
                            return;

                        const ctx = getContext("2d");
                        ctx.imageSmoothingEnabled = false;
                        ctx.clearRect(0, 0, pixelCanvas.width, pixelCanvas.height);

                        const base = root.iconColor;
                        const boosted = root.sparkBoosted;
                        const palette = {
                            "b": pixelCanvas.cssColor(base),
                            "a": pixelCanvas.cssColor(Qt.rgba(base.r, base.g, base.b, boosted ? 0.62 : 0.42)),
                            "s": pixelCanvas.cssColor(boosted ? Qt.lighter(base, 1.52) : base)
                        };

                        const lifted = root.hoverActive;
                        const rows = [
                            "................",
                            "................",
                            lifted ? ".......ss......." : "................",
                            ".bbb...ss...bbb.",
                            lifted ? ".bbb........bbb." : ".bbb...ss...bbb.",
                            "..bbb......bbb..",
                            ".abbb......bbba.",
                            ".a.bbb....bbb.a.",
                            "..a.bbb..bbb.a..",
                            "..a.bbb..bbb.a..",
                            "...a.bb..bb.a...",
                            "...a.bb..bb.a...",
                            "....a.b..b.a....",
                            ".....aa..aa.....",
                            "......aaaa......",
                            ".......aa......."
                        ];

                        const xs = new Array(17);
                        const ys = new Array(17);
                        for (let i = 0; i <= 8; i++) {
                            xs[i] = Math.round(i * w / 16);
                            ys[i] = Math.round(i * h / 16);
                        }
                        for (let i = 9; i <= 16; i++) {
                            xs[i] = w - xs[16 - i];
                            ys[i] = h - ys[16 - i];
                        }

                        for (let r = 0; r < 16; r++) {
                            const row = rows[r];
                            const y0 = ys[r];
                            const cellH = ys[r + 1] - y0;
                            if (cellH <= 0)
                                continue;

                            let c = 0;
                            while (c < 16) {
                                const ch = row.charAt(c);
                                let runEnd = c + 1;
                                while (runEnd < 16 && row.charAt(runEnd) === ch)
                                    runEnd++;

                                if (ch !== ".") {
                                    const col = palette[ch];
                                    const x0 = xs[c];
                                    const spanW = xs[runEnd] - x0;
                                    if (col && spanW > 0) {
                                        ctx.fillStyle = col;
                                        ctx.fillRect(x0, y0, spanW, cellH);
                                    }
                                }
                                c = runEnd;
                            }
                        }
                    }
                }
            }
        }
    }

    SequentialAnimation {
        id: introAnim

        running: root.animationsAllowed && root.enableIntroAnim

        PropertyAction {
            target: markContainer
            property: "scale"
            value: 0.8
        }

        NumberAnimation {
            target: markContainer
            property: "scale"
            from: 0.8
            to: 1.0
            duration: Constants.animNormal
            easing.type: Easing.OutBack
            easing.overshoot: 1.25
        }
    }

    Timer {
        id: shimmerScheduleTimer

        interval: 8000
        repeat: false
        running: root.intervalAllowed
            && !root.hovered
            && !shimmerResetTimer.running
            && !introAnim.running
        onTriggered: {
            root.shimmerActive = true;
            shimmerResetTimer.restart();
        }
    }

    Timer {
        id: shimmerResetTimer

        interval: 420
        repeat: false
        onTriggered: root.shimmerActive = false
    }

    layer.effect: MultiEffect {
        id: shadowEffect

        autoPaddingEnabled: true
        shadowEnabled: true
        shadowColor: root.iconColor
        shadowBlur: 0.4
        shadowOpacity: 0.65
        shadowHorizontalOffset: 0
        shadowVerticalOffset: 0
    }
}
