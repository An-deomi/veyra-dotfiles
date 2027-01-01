import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import qs.Core
import qs.Core.Services
import qs.Core.Utils

Rectangle {
    id: bgRect

    property bool isDark: ColorUtils.isDark(Theme.bg)
    property real driftPhase: -1
    readonly property color accentSparkle: Qt.lighter(Theme.accent, 1.35)
    readonly property color compSparkle: Qt.lighter(Theme.accentComplementary, 1.35)
    // Pause continuous 60 FPS background ambient animations when lock widgets are active or animations are disabled.
    readonly property bool animateAmbient: bgRect.visible
        && HyprlandService.enableAnimations
        && !(SettingsService.lockScreenShowWidgets && LockScreenWidgetRegistry.hasActiveWidgets)

    SequentialAnimation on driftPhase {
        running: bgRect.animateAmbient
        loops: Animation.Infinite

        NumberAnimation {
            from: -1
            to: 1
            duration: 7000
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            from: 1
            to: -1
            duration: 7000
            easing.type: Easing.InOutSine
        }

    }

    // The lock screen must remain fully opaque regardless of shell panel transparency.
    color: Theme.opaqueBg
    opacity: 1

    Image {
        id: wallpaperImg

        anchors.fill: parent
        sourceSize: Qt.size(480, 270)
        source: {
            const custom = String(SettingsService.lockScreenCustomWallpaper || "").trim();
            const p = custom !== "" ? custom : WallpaperManager.currentImagePath;
            if (!p)
                return "";

            return p.startsWith("file://") ? p : ("file://" + p);
        }
        fillMode: {
            let mode = HyprlandService.wpResizeMode;
            if (mode === "fit")
                return Image.PreserveAspectFit;

            if (mode === "stretch")
                return Image.Stretch;

            return Image.PreserveAspectCrop;
        }
        horizontalAlignment: {
            let g = HyprlandService.wpCropGravity || "center";
            if (g.includes("left"))
                return Image.AlignLeft;

            if (g.includes("right"))
                return Image.AlignRight;

            return Image.AlignHCenter;
        }
        verticalAlignment: {
            let g = HyprlandService.wpCropGravity || "center";
            if (g.includes("top"))
                return Image.AlignTop;

            if (g.includes("bottom"))
                return Image.AlignBottom;

            return Image.AlignVCenter;
        }
        asynchronous: true
        cache: true
        layer.enabled: SettingsService.lockScreenBackgroundBlur > 0
        layer.textureSize: Qt.size(480, 270)

        layer.effect: MultiEffect {
            blurEnabled: SettingsService.lockScreenBackgroundBlur > 0
            blur: SettingsService.lockScreenBackgroundBlur
            blurMax: Constants.size5Xl
        }

    }

    Rectangle {
        anchors.fill: parent
        color: Theme.opaqueBg
        opacity: SettingsService.lockScreenBackgroundDim
    }

    Item {
        anchors.fill: parent
        opacity: 0.03

        Repeater {
            model: Math.ceil(parent.width / (Constants.size5Xl * 1.5))

            Rectangle {
                x: index * (Constants.size5Xl * 1.5)
                width: 1
                height: parent.height
                color: Theme.muted
            }

        }

        Repeater {
            model: Math.ceil(parent.height / (Constants.size5Xl * 1.5))

            Rectangle {
                y: index * (Constants.size5Xl * 1.5)
                width: parent.width
                height: 1
                color: Theme.muted
            }

        }

    }

    Shape {
        id: topRadialGlow

        readonly property real hOff: (parent.width / 3) + (bgRect.driftPhase * 48)
        readonly property real vOff: (-parent.height / 3.5) + (bgRect.driftPhase * 28)

        width: parent.height * 2 / 3
        height: parent.height * 2 / 3
        x: (parent.width / 2 + hOff) - width / 2
        y: (parent.height / 2 + vOff) - height / 2
        layer.enabled: true
        layer.textureSize: Qt.size(256, 256)
        transform: Scale {
            origin.x: topRadialGlow.width / 2
            origin.y: topRadialGlow.height / 2
            xScale: bgRect.height > 0 ? bgRect.width / bgRect.height : 1
            yScale: 1
        }

        ShapePath {
            strokeWidth: -1

            fillGradient: RadialGradient {
                centerX: topRadialGlow.width / 2
                centerY: topRadialGlow.height / 2
                focalX: topRadialGlow.width / 2
                focalY: topRadialGlow.height / 2
                centerRadius: topRadialGlow.width / 2

                GradientStop {
                    position: 0
                    color: Theme.bgAccentComplementary
                }

                GradientStop {
                    position: 1
                    color: "transparent"
                }
            }

            PathMove { x: 0; y: 0 }
            PathLine { x: topRadialGlow.width; y: 0 }
            PathLine { x: topRadialGlow.width; y: topRadialGlow.height }
            PathLine { x: 0; y: topRadialGlow.height }
            PathLine { x: 0; y: 0 }
        }
    }

    Shape {
        id: bottomRadialGlow

        readonly property real hOff: (-parent.width / 3) - (bgRect.driftPhase * 48)
        readonly property real vOff: (parent.height / 3.5) - (bgRect.driftPhase * 28)

        width: parent.height * 2 / 3
        height: parent.height * 2 / 3
        x: (parent.width / 2 + hOff) - width / 2
        y: (parent.height / 2 + vOff) - height / 2
        layer.enabled: true
        layer.textureSize: Qt.size(256, 256)
        transform: Scale {
            origin.x: bottomRadialGlow.width / 2
            origin.y: bottomRadialGlow.height / 2
            xScale: bgRect.height > 0 ? bgRect.width / bgRect.height : 1
            yScale: 1
        }

        ShapePath {
            strokeWidth: -1

            fillGradient: RadialGradient {
                centerX: bottomRadialGlow.width / 2
                centerY: bottomRadialGlow.height / 2
                focalX: bottomRadialGlow.width / 2
                focalY: bottomRadialGlow.height / 2
                centerRadius: bottomRadialGlow.width / 2

                GradientStop {
                    position: 0
                    color: Theme.bgAccent
                }

                GradientStop {
                    position: 1
                    color: "transparent"
                }
            }

            PathMove { x: 0; y: 0 }
            PathLine { x: bottomRadialGlow.width; y: 0 }
            PathLine { x: bottomRadialGlow.width; y: bottomRadialGlow.height }
            PathLine { x: 0; y: bottomRadialGlow.height }
            PathLine { x: 0; y: 0 }
        }
    }

    // Gentle floating ambient sparkles matching SDDM's veyra-glass look.
    Item {
        anchors.fill: parent

        Repeater {
            model: [
                { glyph: "✦", rx: 0.16, ry: 0.28, sz: 14, dur: 5200, col: 0 },
                { glyph: "✧", rx: 0.24, ry: 0.68, sz: 12, dur: 6100, col: 1 },
                { glyph: "✿", rx: 0.12, ry: 0.80, sz: 13, dur: 5800, col: 1 },
                { glyph: "·", rx: 0.34, ry: 0.22, sz: 18, dur: 4600, col: 0 },
                { glyph: "✦", rx: 0.82, ry: 0.25, sz: 15, dur: 5500, col: 1 },
                { glyph: "✧", rx: 0.74, ry: 0.72, sz: 13, dur: 6400, col: 0 },
                { glyph: "✿", rx: 0.88, ry: 0.60, sz: 12, dur: 5900, col: 0 },
                { glyph: "·", rx: 0.66, ry: 0.18, sz: 18, dur: 4900, col: 1 }
            ]

            delegate: Text {
                required property var modelData
                property real drift: 0

                x: bgRect.width * modelData.rx
                y: (bgRect.height * modelData.ry) - drift
                text: modelData.glyph
                font.family: Constants.fontFamily
                font.pixelSize: modelData.sz
                color: modelData.col === 0 ? bgRect.accentSparkle : bgRect.compSparkle
                opacity: 0.24

                SequentialAnimation on drift {
                    running: bgRect.animateAmbient
                    loops: Animation.Infinite

                    NumberAnimation {
                        from: -10
                        to: 10
                        duration: modelData.dur
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        from: 10
                        to: -10
                        duration: modelData.dur
                        easing.type: Easing.InOutSine
                    }
                }

                SequentialAnimation on opacity {
                    running: bgRect.animateAmbient
                    loops: Animation.Infinite

                    NumberAnimation {
                        from: 0.12
                        to: 0.32
                        duration: modelData.dur * 0.7
                        easing.type: Easing.InOutSine
                    }

                    NumberAnimation {
                        from: 0.32
                        to: 0.12
                        duration: modelData.dur * 0.7
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }
    }

}
