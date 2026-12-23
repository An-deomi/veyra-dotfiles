import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

SettingRowTemplate {
    id: root

    property alias checked: settingSwitch.checked
    property bool defaultValue: false

    signal toggled(bool checked)

    // Drives the group-level reset. Emits the normal signal instead of writing
    // `checked` directly so the page's binding stays intact.
    function resetToDefault() {
        if (root.checked !== root.defaultValue)
            root.toggled(root.defaultValue);
    }

    Switch {
        id: settingSwitch

        z: 10
        Layout.alignment: Qt.AlignVCenter
        opacity: root.enabled ? 1 : 0.45
        activeFocusOnTab: root.enabled
        Accessible.role: Accessible.CheckBox
        Accessible.name: root.label || ""
        Accessible.checked: settingSwitch.checked
        onToggled: root.toggled(checked)
        implicitWidth: 48
        implicitHeight: 28

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        indicator: Item {
            implicitWidth: 48
            implicitHeight: 28

            // Focus ring
            Rectangle {
                visible: settingSwitch.activeFocus
                x: -3
                y: (settingSwitch.pressed ? 1 : 0) - 3
                width: parent.width + 6
                height: 32
                radius: Tokens.pixelMode ? 0 : 16
                color: "transparent"
                border.width: 2
                border.color: Tokens.focusRing
            }

            // Hard-offset shadow
            Rectangle {
                x: 0
                y: 2
                width: parent.width
                height: 26
                radius: Tokens.pixelMode ? 0 : 13
                color: Tokens.hardShadowColor
            }

            // Chunky Neo-Cartoon switch track
            Rectangle {
                x: 0
                y: settingSwitch.pressed ? 1 : 0
                width: parent.width
                height: 26
                radius: Tokens.pixelMode ? 0 : 13
                color: settingSwitch.checked ? Tokens.accent : Tokens.surface2
                border.width: Tokens.outlineWidth
                border.color: settingSwitch.activeFocus
                    ? Tokens.outlineActive
                    : (settingSwitch.checked
                        ? Tokens.outlineContrast
                        : (settingSwitch.hovered ? Tokens.outlineActive : Tokens.outlineStrong))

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
                    id: knob

                    x: settingSwitch.checked ? parent.width - width - 4 : 4
                    y: (parent.height - height) / 2
                    width: settingSwitch.pressed ? 21 : 18
                    height: 18
                    radius: Tokens.pixelMode ? 0 : 9
                    color: settingSwitch.checked ? Tokens.surface0 : Tokens.textPrimary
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
                        ColorAnimation { duration: Constants.animFast }
                    }
                }
            }
        }
    }
}
