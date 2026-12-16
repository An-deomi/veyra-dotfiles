import QtQuick
import QtQuick.Shapes
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property var widget
    readonly property bool isOpen: widget ? widget.isOpen : false
    readonly property real preferredWidth: widget ? widget.smoothPreferredWidth : 0
    readonly property real preferredHeight: widget ? widget.smoothPreferredHeight : 0
    readonly property color backgroundColor: widget ? widget.backgroundColor : Theme.bg
    readonly property real windowRadius: widget ? widget.smoothWindowRadius : 0
    readonly property real contentPadding: widget ? widget.smoothContentPadding : 0
    readonly property bool positionAtBottom: widget ? widget.positionAtBottom : false
    property alias contentSlot: contentLayoutContainer
    property alias container: mainContainer
    property bool isHandover: false
    property bool isClosing: false
    readonly property real bounceProgress: widget ? widget.bounceProgress : 0

    anchors.fill: parent

    Item {
        id: mainContainer

        readonly property real closedY: root.height > 0 ? (root.height + 20) : 1200
        readonly property real targetY: positionAtBottom ? Math.round(root.height - preferredHeight - 8) : Math.round((root.height - preferredHeight) / 2)

        width: Math.round(preferredWidth)
        height: Math.round(preferredHeight)
        anchors.horizontalCenter: parent.horizontalCenter
        transformOrigin: positionAtBottom ? Item.Bottom : Item.Center
        y: positionAtBottom ? Math.round(closedY + (targetY - closedY) * bounceProgress) : Math.round(targetY + (1 - bounceProgress) * 20)
        scale: positionAtBottom ? 1 : (0.96 + 0.04 * bounceProgress)

        // Solid Neo-Cartoon hard-offset crescent shadow (zero blur shader, zero bleed-through)
        Shape {
            id: hardShadowShape

            readonly property bool showShadow: (widget ? widget.enableShadow : true) && !DisplayProfileService.gameModeActive
            readonly property int dy: Tokens.cardShadowOffset

            anchors.left: floatingBg.left
            anchors.right: floatingBg.right
            anchors.top: floatingBg.top
            height: floatingBg.height + dy
            visible: showShadow
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: Tokens.hardShadowColor

                PathSvg {
                    path: {
                        const w = floatingBg.width;
                        const h = floatingBg.height;
                        const dy = hardShadowShape.dy;
                        if (w <= 0 || h <= 0 || dy <= 0)
                            return "";
                        const r = Math.max(0, Math.min(floatingBg.radius, w / 2, h / 2));
                        if (r <= 0.1)
                            return `M 0 ${h} L 0 ${h + dy} L ${w} ${h + dy} L ${w} ${h} Z`;
                        return `M 0 ${h - r} L 0 ${h - r + dy} A ${r} ${r} 0 0 0 ${r} ${h + dy} L ${w - r} ${h + dy} A ${r} ${r} 0 0 0 ${w} ${h - r + dy} L ${w} ${h - r} A ${r} ${r} 0 0 1 ${w - r} ${h} L ${r} ${h} A ${r} ${r} 0 0 1 0 ${h - r} Z`;
                    }
                }
            }
        }

        Rectangle {
            id: floatingBg

            anchors.fill: parent
            radius: Math.round(windowRadius)
            color: root.backgroundColor
            clip: true

            Item {
                id: contentLayoutContainer

                anchors.fill: parent
                anchors.margins: contentPadding
                clip: contentPadding > 0
            }

        }

        Rectangle {
            z: 2
            anchors.fill: floatingBg
            radius: floatingBg.radius
            color: "transparent"
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong
        }

        // Prevent clicks on the container from reaching the dismiss area
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

    }

}
