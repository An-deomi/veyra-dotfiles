import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

PanelWindow {
    id: root

    property string text: ""
    property string speakerName: "SHIERO"
    property real anchorCenterX: 960
    property real barBottomY: 42
    property bool bubbleOpen: false

    signal dismissed()

    readonly property real bubbleW: Math.min(280, Math.max(148, quoteText.implicitWidth + 24))
    readonly property real bubbleH: quoteCol.implicitHeight + 18
    readonly property real bubbleX: Math.max(12, Math.min(root.width - bubbleW - 12, Math.round(root.anchorCenterX - bubbleW / 2)))
    readonly property real pointerX: Math.max(8, Math.min(bubbleW - 16, Math.round(root.anchorCenterX - bubbleX - 4)))

    WlrLayershell.namespace: "veyra-pixel-shiero-bubble"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    focusable: false
    surfaceFormat.opaque: false
    color: "transparent"
    visible: root.bubbleOpen && root.text !== ""
    implicitHeight: Math.round(root.barBottomY + bubbleH + 24)

    anchors {
        top: true
        left: true
        right: true
    }

    mask: Region {
        x: root.visible ? bubbleHost.x : 0
        y: root.visible ? bubbleHost.y : 0
        width: root.visible ? bubbleHost.width : 0
        height: root.visible ? (bubbleHost.height + 4) : 0
    }

    Item {
        id: bubbleHost

        x: root.bubbleX
        y: Math.round(root.barBottomY + 8)
        width: root.bubbleW
        height: root.bubbleH

        // Pixel pointer notch pointing up at Shiero
        Rectangle {
            x: root.pointerX - 1
            y: -6
            width: 10
            height: 6
            color: Theme.accent
        }
        Rectangle {
            x: root.pointerX + 1
            y: -4
            width: 6
            height: 6
            color: Tokens.surface0
            z: 2
        }

        // Hard pixel shadow
        Rectangle {
            x: 3
            y: 3
            width: parent.width
            height: parent.height
            radius: 0
            color: Tokens.hardShadowColor
        }

        Rectangle {
            id: bubbleBox

            anchors.fill: parent
            radius: 0
            color: Tokens.surface0
            border.width: 2
            border.color: Theme.accent

            ColumnLayout {
                id: quoteCol

                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                anchors.topMargin: 8
                anchors.bottomMargin: 8
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Rectangle {
                        width: 6
                        height: 6
                        color: Theme.accent
                    }

                    ThemedText {
                        text: root.speakerName
                        customSize: 9
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 1
                        color: Theme.accent
                    }

                    Item { Layout.fillWidth: true }
                }

                ThemedText {
                    id: quoteText

                    Layout.fillWidth: true
                    text: root.text
                    customSize: 12
                    color: Tokens.textPrimary
                    wrapMode: Text.WordWrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.dismissed()
        }
    }
}
