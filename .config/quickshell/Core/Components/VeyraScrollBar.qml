import QtQuick
import QtQuick.Controls
import qs.Core

ScrollBar {
    id: control

    policy: ScrollBar.AsNeeded
    hoverEnabled: true
    implicitWidth: orientation === Qt.Vertical ? 8 : 0
    implicitHeight: orientation === Qt.Horizontal ? 8 : 0
    padding: 1

    background: Rectangle {
        color: "transparent"
    }

    contentItem: Rectangle {
        implicitWidth: 6
        implicitHeight: 6
        radius: 3
        color: control.pressed
            ? Tokens.accent
            : (control.hovered ? Tokens.outlineActive : Tokens.outlineStrong)
        border.width: 1
        border.color: Tokens.outlineContrast
        opacity: (control.policy === ScrollBar.AlwaysOn || control.active || control.hovered || control.pressed) ? 1.0 : 0.45

        Behavior on color {
            ColorAnimation {
                duration: Constants.animFast
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Constants.animFast
            }
        }
    }
}
