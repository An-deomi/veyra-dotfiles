import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

SettingRowTemplate {
    id: root

    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property real defaultValue: 1
    property string suffix: ""
    property int decimals: 0
    property bool allowOff: false
    property string offText: "Off"

    signal moved(real val)

    function resetToDefault() {
        if (root.value !== root.defaultValue)
            root.moved(root.defaultValue);
    }

    RowLayout {
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        spacing: 6
        opacity: root.enabled ? 1 : 0.45

        // Minus Button
        Rectangle {
            readonly property bool atMin: root.value <= root.from
            width: 34
            height: 34
            radius: Chrome.radiusSm
            color: minusArea.containsMouse && !atMin ? Chrome.accentTint : Theme.bgTertiary
            scale: minusArea.pressed && !atMin ? 0.94 : 1
            border.width: Chrome.borderWidth
            border.color: minusArea.containsMouse && !atMin ? Chrome.accentTintStrong : Chrome.borderColor
            opacity: atMin ? 0.55 : 1

            SvgIcon {
                anchors.centerIn: parent
                icon: "minus"
                iconSize: 14
                iconColor: parent.atMin ? Theme.muted : (minusArea.containsMouse ? Theme.accent : Theme.fg)
                flat: true
            }

            MouseArea {
                id: minusArea

                anchors.fill: parent
                hoverEnabled: true
                enabled: root.enabled && !parent.atMin
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    let newVal = root.value - root.stepSize;
                    if (newVal < root.from)
                        newVal = root.from;
                    root.moved(newVal);
                }
            }

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
            Behavior on scale { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutQuart } }
        }

        // Center Value Input
        Rectangle {
            Layout.preferredWidth: Math.max(62, contentRow.implicitWidth + 20)
            Layout.preferredHeight: 34
            radius: Chrome.radiusSm
            color: Theme.bgTertiary
            border.width: valueInput.activeFocus ? Chrome.focusRingWidth : Chrome.borderWidth
            border.color: valueInput.activeFocus ? Chrome.focusRingColor : Chrome.borderColor

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.IBeamCursor
                onClicked: valueInput.forceActiveFocus()
            }

            Row {
                id: contentRow

                anchors.centerIn: parent
                spacing: 3

                TextInput {
                    id: valueInput

                    function updateDisplay() {
                        text = (root.allowOff && root.value <= 0.001) ? root.offText : root.value.toFixed(root.decimals);
                    }

                    font.family: Constants.fontFamily
                    font.bold: true
                    font.features: ({ "tnum": 1 })
                    font.pixelSize: Math.round(Constants.sizeSm * SettingsService.fontScale)
                    color: root.allowOff && root.value <= 0.001 && !activeFocus ? Theme.muted : Theme.fg
                    selectByMouse: true
                    horizontalAlignment: TextInput.AlignHCenter
                    verticalAlignment: TextInput.AlignVCenter
                    onActiveFocusChanged: {
                        if (activeFocus) {
                            text = root.value.toFixed(root.decimals);
                            selectAll();
                        } else {
                            updateDisplay();
                        }
                    }
                    Component.onCompleted: updateDisplay()
                    onEditingFinished: {
                        let parsed = parseFloat(text);
                        if (isNaN(parsed) || parsed < root.from || parsed > root.to)
                            parsed = root.defaultValue;
                        root.moved(parsed);
                        valueInput.focus = false;
                        updateDisplay();
                    }

                    Connections {
                        target: root
                        function onValueChanged() {
                            if (!valueInput.activeFocus)
                                valueInput.updateDisplay();
                        }
                    }
                }

                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.suffix
                    color: Theme.muted
                    customSize: Constants.sizeXs + 1
                    visible: root.suffix !== "" && (!root.allowOff || root.value > 0.001 || valueInput.activeFocus)
                }
            }

            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
        }

        // Plus Button
        Rectangle {
            readonly property bool atMax: root.value >= root.to
            width: 34
            height: 34
            radius: Chrome.radiusSm
            color: plusArea.containsMouse && !atMax ? Chrome.accentTint : Theme.bgTertiary
            scale: plusArea.pressed && !atMax ? 0.94 : 1
            border.width: Chrome.borderWidth
            border.color: plusArea.containsMouse && !atMax ? Chrome.accentTintStrong : Chrome.borderColor
            opacity: atMax ? 0.55 : 1

            SvgIcon {
                anchors.centerIn: parent
                icon: "plus"
                iconSize: 14
                iconColor: parent.atMax ? Theme.muted : (plusArea.containsMouse ? Theme.accent : Theme.fg)
                flat: true
            }

            MouseArea {
                id: plusArea

                anchors.fill: parent
                hoverEnabled: true
                enabled: root.enabled && !parent.atMax
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    let newVal = root.value + root.stepSize;
                    if (newVal > root.to)
                        newVal = root.to;
                    root.moved(newVal);
                }
            }

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }
            Behavior on scale { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutQuart } }
        }
    }
}
