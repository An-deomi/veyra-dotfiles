import QtQuick
import Quickshell
import qs.Core

Item {
    id: root

    property color backgroundColor: Theme.bgTertiary
    property int contentPadding: Constants.sizeLg
    property int cardRadius: Constants.sizeSm
    property bool useBorder: true
    property color borderColor: Tokens.outlineSubtle
    property bool useShadow: true
    property int shadowOffset: Tokens.cardShadowOffset
    readonly property int _effectiveShadowOffset: (root.useShadow && root.backgroundColor.a > 0.01)
        ? root.shadowOffset
        : 0
    readonly property color _faceColor: {
        if (root.backgroundColor.a <= 0.01)
            return "transparent";
        if (root.backgroundColor.a >= 0.99)
            return root.backgroundColor;
        const effA = Math.min(1.0, Math.max(root.backgroundColor.a, Theme.isDark ? 0.11 : 0.08));
        const base = Tokens.surface0;
        return Qt.rgba(
            base.r * (1 - effA) + root.backgroundColor.r * effA,
            base.g * (1 - effA) + root.backgroundColor.g * effA,
            base.b * (1 - effA) + root.backgroundColor.b * effA,
            1.0
        );
    }
    readonly property color _effectiveBorderColor: Qt.colorEqual(root.borderColor, Theme.border)
        ? Tokens.outlineSubtle
        : root.borderColor
    default property alias content: innerContainer.data

    signal clicked(var mouse)

    implicitWidth: {
        let maxW = 0;
        for (let i = 0; i < innerContainer.children.length; i++) {
            let child = innerContainer.children[i];
            if (child.visible && child.implicitWidth > maxW)
                maxW = child.implicitWidth;

        }
        return maxW + contentPadding * 2;
    }
    implicitHeight: {
        let maxH = 0;
        for (let i = 0; i < innerContainer.children.length; i++) {
            let child = innerContainer.children[i];
            if (child.visible && child.implicitHeight > maxH)
                maxH = child.implicitHeight;

        }
        return maxH + contentPadding * 2 + root._effectiveShadowOffset;
    }

    // Hard-offset Neo-Cartoon shadow (zero shader/VRAM overhead)
    Rectangle {
        visible: root._effectiveShadowOffset > 0
        x: 0
        y: root._effectiveShadowOffset
        width: parent.width
        height: Math.max(0, parent.height - root._effectiveShadowOffset)
        radius: Tokens.pixelMode ? 0 : root.cardRadius
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: cardFace

        x: 0
        y: 0
        width: parent.width
        height: Math.max(0, parent.height - root._effectiveShadowOffset)
        color: root._faceColor
        radius: Tokens.pixelMode ? 0 : root.cardRadius
        border.width: (root.useBorder && !Tokens.pixelMode) ? Tokens.outlineWidth : 0
        border.color: (root.useBorder && !Tokens.pixelMode) ? root._effectiveBorderColor : "transparent"

        Item {
            id: innerContainer

            anchors.fill: parent
            anchors.margins: root.contentPadding
        }

        LazyLoader {
            id: pixelCardBorderLoader

            active: Tokens.pixelMode && root.useBorder

            component: Component {
                PixelBorderFrame {
                    parent: cardFace
                    anchors.fill: parent
                    z: 4
                    tintColor: Qt.colorEqual(root._effectiveBorderColor, Tokens.outlineActive)
                        ? Theme.accent
                        : Qt.tint(Theme.accent, Qt.rgba(Tokens.surface0.r, Tokens.surface0.g, Tokens.surface0.b, 0.35))
                }
            }
        }

        Behavior on color {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

        Behavior on border.color {
            ColorAnimation {
                duration: Constants.animFast
            }

        }

    }

}
