import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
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

    Item {
        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitHeight: 38
        implicitWidth: spinRow.implicitWidth + Tokens.outlineWidth * 2
        opacity: root.enabled ? 1 : 0.45

        // Hard-offset shadow
        Rectangle {
            x: 0
            y: 2
            width: parent.width
            height: 36
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
        }

        // Clipped interior so minus/plus hover fills never bleed outside rounded corners
        ClippingRectangle {
            x: Tokens.outlineWidth
            y: Tokens.outlineWidth
            width: parent.width - Tokens.outlineWidth * 2
            height: 36 - Tokens.outlineWidth * 2
            radius: Math.max(0, Tokens.radiusMd - Tokens.outlineWidth)
            color: Tokens.surface0

            RowLayout {
                id: spinRow

                anchors.fill: parent
                spacing: 0

                // Minus zone
                Item {
                    id: minusZone

                    readonly property bool atMin: root.value <= root.from

                    Layout.preferredWidth: 32
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        color: minusZone.atMin
                            ? Tokens.surface1
                            : (minusArea.pressed
                                ? Tokens.surfaceAccentStrong
                                : (minusArea.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1))

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: minusArea.pressed && !minusZone.atMin ? 1 : 0
                        icon: "pixel-minus"
                        crisp: true
                        iconSize: 12
                        iconColor: minusZone.atMin
                            ? Tokens.textMuted
                            : (minusArea.containsMouse ? Tokens.accent : Tokens.textPrimary)
                        flat: true
                    }

                    MouseArea {
                        id: minusArea

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.enabled && !minusZone.atMin
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let newVal = root.value - root.stepSize;
                            if (newVal < root.from)
                                newVal = root.from;
                            root.moved(newVal);
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Tokens.outlineWidth
                    Layout.fillHeight: true
                    color: Tokens.outlineSubtle
                }

                // Center Value Input
                Item {
                    Layout.minimumWidth: 54
                    Layout.preferredWidth: Math.max(54, contentRow.implicitWidth + 16)
                    Layout.fillHeight: true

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

                            font.family: Tokens.fontFamily
                            font.bold: true
                            font.features: ({ "tnum": 1 })
                            font.pixelSize: Math.round(Constants.sizeSm * SettingsService.fontScale)
                            color: root.allowOff && root.value <= 0.001 && !activeFocus ? Tokens.textMuted : Tokens.textPrimary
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
                            color: Tokens.textMuted
                            customSize: Constants.sizeXs + 1
                            visible: root.suffix !== "" && (!root.allowOff || root.value > 0.001 || valueInput.activeFocus)
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: Tokens.outlineWidth
                    Layout.fillHeight: true
                    color: Tokens.outlineSubtle
                }

                // Plus zone
                Item {
                    id: plusZone

                    readonly property bool atMax: root.value >= root.to

                    Layout.preferredWidth: 32
                    Layout.fillHeight: true

                    Rectangle {
                        anchors.fill: parent
                        color: plusZone.atMax
                            ? Tokens.surface1
                            : (plusArea.pressed
                                ? Tokens.surfaceAccentStrong
                                : (plusArea.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface1))

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }
                    }

                    SvgIcon {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: plusArea.pressed && !plusZone.atMax ? 1 : 0
                        icon: "pixel-plus"
                        crisp: true
                        iconSize: 12
                        iconColor: plusZone.atMax
                            ? Tokens.textMuted
                            : (plusArea.containsMouse ? Tokens.accent : Tokens.textPrimary)
                        flat: true
                    }

                    MouseArea {
                        id: plusArea

                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: root.enabled && !plusZone.atMax
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            let newVal = root.value + root.stepSize;
                            if (newVal > root.to)
                                newVal = root.to;
                            root.moved(newVal);
                        }
                    }
                }
            }
        }

        // Sibling 2px crisp border overlay
        Rectangle {
            z: 2
            x: 0
            y: 0
            width: parent.width
            height: 36
            radius: Tokens.radiusMd
            color: "transparent"
            border.width: Tokens.outlineWidth
            border.color: valueInput.activeFocus ? Tokens.outlineActive : Tokens.outlineSubtle

            Behavior on border.color {
                ColorAnimation { duration: Constants.animFast }
            }
        }
    }
}
