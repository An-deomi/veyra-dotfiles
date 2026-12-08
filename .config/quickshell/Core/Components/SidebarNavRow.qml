import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: rowRoot

    property string iconName: ""
    property string labelText: ""
    property string statusText: ""
    property bool isActive: false

    signal rowClicked()

    Layout.fillWidth: true
    Layout.preferredHeight: 35
    radius: Chrome.radiusMd
    scale: tapHandler.pressed ? 0.985 : 1
    color: isActive ? Chrome.accentTint : (hoverHandler.hovered ? Theme.bgTertiary : "transparent")
    border.color: isActive ? Chrome.accentTintStrong : "transparent"
    border.width: Chrome.borderWidth

    Rectangle {
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        width: 3
        height: rowRoot.isActive ? 18 : 0
        radius: 2
        color: Theme.accent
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
            iconColor: rowRoot.isActive ? Theme.accent : (hoverHandler.hovered ? Theme.fg : Theme.muted)
            Layout.alignment: Qt.AlignVCenter

            Behavior on iconColor {
                ColorAnimation { duration: Constants.animFast }
            }
        }

        ThemedText {
            text: rowRoot.labelText
            customSize: Constants.sizeSm
            font.weight: rowRoot.isActive ? Font.DemiBold : Font.Normal
            color: rowRoot.isActive ? Theme.fg : (hoverHandler.hovered ? Theme.fg : Theme.muted)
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
            radius: height / 2
            color: rowRoot.isActive ? Chrome.accentTintStrong : Theme.bgTertiary
            Layout.alignment: Qt.AlignVCenter

            ThemedText {
                id: statusLabel
                anchors.centerIn: parent
                text: rowRoot.statusText
                customSize: Constants.sizeXs
                font.weight: rowRoot.isActive ? Font.Bold : Font.Normal
                font.features: ({ "tnum": 1 })
                color: rowRoot.isActive ? Theme.accent : Theme.muted
            }
        }
    }

    HoverHandler {
        id: hoverHandler
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        id: tapHandler
        onTapped: rowRoot.rowClicked()
    }

    Behavior on color {
        ColorAnimation { duration: Constants.animFast }
    }

    Behavior on border.color {
        ColorAnimation { duration: Constants.animFast }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animFast
            easing.type: Easing.OutQuart
        }
    }
}
