import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string icon: "network"
    property string label: "Network"
    property string value: "Unknown"
    property bool active: false

    signal clicked()

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    implicitHeight: 46
    radius: Chrome.radiusMd
    color: chipHover.hovered
        ? (root.active ? Chrome.accentTintStrong : Theme.bg)
        : (root.active ? Chrome.accentTint : Theme.bgTertiary)
    border.width: Chrome.borderWidth
    border.color: root.active ? Chrome.accentTintStrong : Chrome.borderColor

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

    HoverHandler {
        id: chipHover
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        onTapped: root.clicked()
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
            radius: Chrome.radiusSm
            color: root.active ? Chrome.accentTintStrong : Theme.bgSecondary

            SvgIcon {
                anchors.centerIn: parent
                icon: root.icon
                iconSize: 14
                iconColor: root.active ? Theme.accent : Theme.muted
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
                color: root.active ? Theme.fg : Theme.muted
                Layout.fillWidth: true
                elide: Text.ElideRight
            }

            ThemedText {
                text: root.value
                customSize: Constants.sizeXs + 1
                color: root.active ? Theme.accent : Theme.muted
                Layout.fillWidth: true
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }
}
