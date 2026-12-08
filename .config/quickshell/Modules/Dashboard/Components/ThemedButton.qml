import QtQuick
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string text: ""
    property color textColor: Theme.accent
    property bool disabled: false
    property alias mouseArea: buttonMouse

    signal clicked()

    implicitWidth: buttonLayout.implicitWidth + Constants.sizeLg * 2
    implicitHeight: buttonLayout.implicitHeight + Constants.sizeLg
    radius: Chrome.radiusMd
    color: root.disabled ? Theme.bgTertiary : (buttonMouse.pressed ? Chrome.accentTintStrong : (buttonMouse.containsMouse ? Chrome.accentTint : Theme.bgTertiary))
    scale: (buttonMouse.pressed && !root.disabled) ? 0.95 : 1
    border.width: Chrome.borderWidth
    border.color: root.disabled ? Chrome.borderColor : (buttonMouse.containsMouse ? Theme.accent : Chrome.accentTintStrong)

    Row {
        id: buttonLayout

        anchors.centerIn: parent
        spacing: Constants.sizeXs

        ThemedText {
            text: root.text
            font.bold: true
            color: root.disabled ? Theme.muted : root.textColor
            visible: root.text !== ""
            anchors.verticalCenter: parent.verticalCenter
        }

    }

    MouseArea {
        id: buttonMouse

        anchors.fill: parent
        hoverEnabled: !root.disabled
        cursorShape: root.disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: {
            if (!root.disabled)
                root.clicked();

        }
    }

    Behavior on scale {
        NumberAnimation {
            duration: Constants.animUltraFast
        }

    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animFast
        }

    }

    Behavior on border.width {
        NumberAnimation {
            duration: Constants.animFast
        }

    }

}
