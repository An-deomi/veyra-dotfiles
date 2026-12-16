import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: root

    property string icon: "pixel-ethernet"
    property string label: "Network"
    property string value: "Unknown"
    property bool active: false

    signal clicked()

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    implicitHeight: 48

    HoverHandler {
        id: chipHover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: chipTap
        onTapped: root.clicked()
    }

    Rectangle {
        x: 0
        y: 2
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: Tokens.hardShadowColor
    }

    Rectangle {
        x: 0
        y: chipTap.pressed ? Tokens.pressShiftY : 0
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: root.active
            ? (chipHover.hovered ? Tokens.surfaceAccentStrong : Tokens.surfaceAccentWarm)
            : (chipHover.hovered ? Tokens.surface2 : Tokens.surface1)
        border.width: Tokens.outlineWidth
        border.color: root.active
            ? Tokens.outlineActive
            : (chipHover.hovered ? Tokens.outlineStrong : Tokens.outlineSubtle)

        Behavior on y {
            NumberAnimation {
                duration: Tokens.pressDuration
                easing.type: Easing.OutCubic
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

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeXs + 2
            anchors.rightMargin: Constants.sizeXs + 2
            spacing: Constants.sizeXs

            Rectangle {
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusSm
                color: root.active ? Tokens.accent : Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: root.active ? Tokens.outlineContrast : Tokens.outlineSubtle

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    iconSize: 14
                    iconColor: root.active ? Tokens.surface0 : Tokens.textMuted
                    flat: true
                }
            }

            ColumnLayout {
                spacing: 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignVCenter

                ThemedText {
                    text: root.label
                    customSize: Constants.sizeXs + 1
                    font.bold: true
                    color: root.active ? Tokens.textPrimary : Tokens.textMuted
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                ThemedText {
                    text: root.value
                    customSize: Constants.sizeXs + 1
                    color: root.active ? Tokens.accent : Tokens.textMuted
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
    }
}
