import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: rowRoot

    property string iconName: ""
    property string labelText: ""
    property string statusText: ""
    property bool isActive: false

    signal rowClicked()

    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.preferredHeight: 38

    HoverHandler {
        id: hoverHandler
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tapHandler
        onTapped: rowRoot.rowClicked()
    }

    // Hard-offset shadow behind active row
    Rectangle {
        visible: rowRoot.isActive
        x: 0
        y: 2
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: Tokens.hardShadowColor
    }

    Rectangle {
        id: rowFace

        x: 0
        y: tapHandler.pressed ? Tokens.pressShiftY : 0
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.radiusMd
        color: rowRoot.isActive
            ? Tokens.surfaceAccentWarm
            : (hoverHandler.hovered ? Tokens.surface1 : "transparent")
        border.color: rowRoot.isActive
            ? Tokens.outlineActive
            : (hoverHandler.hovered ? Tokens.outlineSubtle : "transparent")
        border.width: (rowRoot.isActive || hoverHandler.hovered) ? Tokens.outlineWidth : 0

        Behavior on y {
            NumberAnimation {
                duration: Tokens.pressDuration
                easing.type: Easing.OutCubic
            }
        }

        Behavior on color {
            ColorAnimation { duration: Constants.animFast }
        }

        Behavior on border.color {
            ColorAnimation { duration: Constants.animFast }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.leftMargin: 5
            anchors.verticalCenter: parent.verticalCenter
            width: 3
            height: rowRoot.isActive ? 18 : 0
            radius: Tokens.pixelMode ? 0 : 2
            color: Tokens.accent
            opacity: rowRoot.isActive ? 1 : 0

            Behavior on height {
                NumberAnimation {
                    duration: Constants.animFast
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: Constants.animFast
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Constants.sizeMd
            anchors.rightMargin: Constants.sizeSm
            spacing: Constants.sizeSm

            SvgIcon {
                icon: rowRoot.iconName
                iconSize: 16
                flat: true
                iconColor: rowRoot.isActive ? Tokens.accent : (hoverHandler.hovered ? Tokens.textPrimary : Tokens.textMuted)
                Layout.alignment: Qt.AlignVCenter

                Behavior on iconColor {
                    ColorAnimation { duration: Constants.animFast }
                }
            }

            ThemedText {
                text: rowRoot.labelText
                customSize: Constants.sizeSm
                font.weight: rowRoot.isActive ? Font.Bold : Font.Normal
                color: rowRoot.isActive ? Tokens.textPrimary : (hoverHandler.hovered ? Tokens.textPrimary : Tokens.textMuted)
                elide: Text.ElideRight
                Layout.fillWidth: true

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }
            }

            Rectangle {
                visible: rowRoot.statusText !== ""
                implicitHeight: 20
                implicitWidth: Math.max(statusLabel.implicitWidth + 12, 20)
                radius: Tokens.radiusPill
                color: rowRoot.isActive ? Tokens.surfaceAccentStrong : Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: rowRoot.isActive ? Tokens.outlineActive : Tokens.outlineSubtle
                Layout.alignment: Qt.AlignVCenter

                ThemedText {
                    id: statusLabel
                    anchors.centerIn: parent
                    text: rowRoot.statusText
                    customSize: Constants.sizeXs
                    font.weight: rowRoot.isActive ? Font.Bold : Font.Normal
                    font.features: ({ "tnum": 1 })
                    color: rowRoot.isActive ? Tokens.accent : Tokens.textMuted
                }
            }
        }
    }
}
