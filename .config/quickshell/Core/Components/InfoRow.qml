import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string value: ""
    property color labelColor: Tokens.textMuted

    implicitHeight: Math.max(38, rowContent.implicitHeight + Constants.sizeXs * 2)
    Layout.fillWidth: true
    radius: Tokens.radiusSm
    color: rowHover.hovered ? Tokens.surface2 : "transparent"

    Behavior on color {
        ColorAnimation { duration: Constants.animFast }
    }

    HoverHandler {
        id: rowHover
    }

    RowLayout {
        id: rowContent
        anchors.fill: parent
        anchors.leftMargin: Constants.sizeXs
        anchors.rightMargin: Constants.sizeXs
        spacing: Constants.sizeSm

        Rectangle {
            visible: root.icon !== ""
            Layout.preferredWidth: 28
            Layout.preferredHeight: 28
            radius: Tokens.radiusSm
            color: Tokens.surface2
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle

            SvgIcon {
                anchors.centerIn: parent
                icon: root.icon
                flat: true
                iconColor: Tokens.accent
                iconSize: 14
            }
        }

        ThemedText {
            text: root.label
            customSize: Constants.sizeSm
            color: root.labelColor
            elide: Text.ElideRight
            Layout.fillWidth: true
        }

        ThemedText {
            text: root.value
            customSize: Constants.sizeSm
            font.weight: Font.DemiBold
            font.features: ({ "tnum": 1 })
            color: Tokens.textPrimary
            elide: Text.ElideRight
        }
    }
}
