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
        onToggled: root.toggled(checked)
        implicitWidth: 46
        implicitHeight: 26

        HoverHandler {
            cursorShape: Qt.PointingHandCursor
        }

        indicator: Rectangle {
            implicitWidth: 46
            implicitHeight: 26
            radius: height / 2
            color: settingSwitch.checked ? Theme.accent : Theme.bgTertiary
            border.width: settingSwitch.activeFocus ? Chrome.focusRingWidth : (settingSwitch.checked ? 0 : Chrome.borderWidth)
            border.color: settingSwitch.activeFocus ? Chrome.focusRingColor : Chrome.borderColor

            Rectangle {
                id: knob

                x: settingSwitch.checked ? parent.width - width - 3 : 3
                y: (parent.height - height) / 2
                width: 20
                height: 20
                radius: width / 2
                color: settingSwitch.checked ? Theme.bg : (settingSwitch.hovered ? Theme.fg : Theme.muted)
                scale: settingSwitch.pressed ? 0.9 : (settingSwitch.hovered ? 1.06 : 1)

                Behavior on x {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }
            }

            Behavior on color {
                ColorAnimation { duration: Constants.animFast }
            }

            Behavior on border.color {
                ColorAnimation { duration: Constants.animFast }
            }
        }
    }
}
