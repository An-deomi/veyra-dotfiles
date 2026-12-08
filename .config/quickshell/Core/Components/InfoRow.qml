import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string icon: ""
    property string label: ""
    property string value: ""
    property color labelColor: Theme.muted

    implicitHeight: Math.max(38, rowContent.implicitHeight + Constants.sizeXs * 2)
    Layout.fillWidth: true
    radius: Chrome.radiusSm
    color: rowHover.hovered ? Theme.bgTertiary : "transparent"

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
            radius: Chrome.radiusSm
            color: Theme.bgTertiary
            border.width: Chrome.borderWidth
            border.color: Chrome.borderColor

            SvgIcon {
                anchors.centerIn: parent
                icon: root.icon
                flat: true
                iconColor: Theme.accent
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
            color: Theme.fg
            elide: Text.ElideRight
        }
    }
}
