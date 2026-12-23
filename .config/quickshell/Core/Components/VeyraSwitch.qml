import QtQuick
import qs.Core

Item {
    id: root

    property bool checked: false
    property bool enabled: true
    property bool compact: true
    property string accessibleName: ""

    signal toggled(bool checked)

    implicitWidth: compact ? 42 : 48
    implicitHeight: compact ? 26 : 28
    opacity: enabled ? 1.0 : 0.45
    activeFocusOnTab: root.enabled

    Accessible.role: Accessible.CheckBox
    Accessible.checked: root.checked
    Accessible.name: root.accessibleName

    Keys.onSpacePressed: (event) => {
        if (root.enabled) {
            root.toggled(!root.checked);
            event.accepted = true;
        }
    }
    Keys.onReturnPressed: (event) => {
        if (root.enabled) {
            root.toggled(!root.checked);
            event.accepted = true;
        }
    }
    Keys.onEnterPressed: (event) => {
        if (root.enabled) {
            root.toggled(!root.checked);
            event.accepted = true;
        }
    }

    MouseArea {
        id: swMouse

        anchors.fill: parent
        hoverEnabled: true
        enabled: root.enabled
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.toggled(!root.checked)
    }

    // Focus ring
    Rectangle {
        visible: root.activeFocus
        x: -3
        y: track.y - 3
        width: track.width + 6
        height: track.height + 6
        radius: Tokens.pixelMode ? 0 : height / 2
        color: "transparent"
        border.width: 2
        border.color: Tokens.focusRing
    }

    // Hard-offset shadow
    Rectangle {
        x: 0
        y: 2
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.pixelMode ? 0 : height / 2
        color: Tokens.hardShadowColor
    }

    // Chunky Neo-Cartoon track
    Rectangle {
        id: track

        x: 0
        y: swMouse.pressed ? 1 : 0
        width: parent.width
        height: Math.max(0, parent.height - 2)
        radius: Tokens.pixelMode ? 0 : height / 2
        color: root.checked ? Tokens.accent : Tokens.surface2
        border.width: Tokens.outlineWidth
        border.color: root.checked
            ? Tokens.outlineContrast
            : (swMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)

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

        Rectangle {
            id: knob

            readonly property int knobBaseSize: root.compact ? 16 : 18

            x: root.checked ? parent.width - width - 4 : 4
            y: Math.round((parent.height - height) / 2)
            width: knobBaseSize + (swMouse.pressed ? 3 : 0)
            height: knobBaseSize
            radius: Tokens.pixelMode ? 0 : height / 2
            color: root.checked ? Tokens.surface0 : Tokens.textPrimary
            border.width: 2
            border.color: Tokens.outlineContrast

            Behavior on width {
                NumberAnimation {
                    duration: Tokens.pressDuration
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on x {
                NumberAnimation {
                    duration: Constants.animFast
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }
        }
    }
}
