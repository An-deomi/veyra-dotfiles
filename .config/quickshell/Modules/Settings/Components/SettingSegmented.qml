import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

SettingRowTemplate {
    id: root

    property var model: []
    property var currentValue
    property var defaultValue: undefined

    signal activated(var value)

    function resetToDefault() {
        if (root.defaultValue !== undefined && root.currentValue !== root.defaultValue)
            root.activated(root.defaultValue);
    }

    Rectangle {
        id: controlContainer

        property real indicatorX: 0
        property real indicatorWidth: 0

        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
        implicitHeight: 36
        implicitWidth: row.implicitWidth + 6
        radius: Chrome.radiusMd
        color: Theme.bgTertiary
        border.width: controlContainer.activeFocus ? Chrome.focusRingWidth : Chrome.borderWidth
        border.color: controlContainer.activeFocus ? Chrome.focusRingColor : Chrome.borderColor
        opacity: root.enabled ? 1 : 0.45
        activeFocusOnTab: root.enabled

        Keys.onLeftPressed: (event) => {
            if (!root.model || root.model.length === 0)
                return;
            for (let i = 0; i < root.model.length; i++) {
                if (root.model[i].value === root.currentValue && i > 0) {
                    root.activated(root.model[i - 1].value);
                    break;
                }
            }
            event.accepted = true;
        }

        Keys.onRightPressed: (event) => {
            if (!root.model || root.model.length === 0)
                return;
            for (let i = 0; i < root.model.length; i++) {
                if (root.model[i].value === root.currentValue && i < root.model.length - 1) {
                    root.activated(root.model[i + 1].value);
                    break;
                }
            }
            event.accepted = true;
        }

        Rectangle {
            id: activeIndicator

            x: controlContainer.indicatorX + 3
            y: 3
            width: Math.max(0, controlContainer.indicatorWidth)
            height: controlContainer.height - 6
            radius: Chrome.radiusSm
            color: Theme.accent
            visible: width > 0

            Behavior on x {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }
            }

            Behavior on width {
                NumberAnimation {
                    duration: Constants.animNormal
                    easing.type: Easing.OutCubic
                }
            }
        }

        Row {
            id: row

            anchors.verticalCenter: parent.verticalCenter
            x: 3

            Repeater {
                model: root.model

                delegate: Item {
                    property bool isActive: root.currentValue === modelData.value

                    width: Math.max(58, textItem.implicitWidth + 22)
                    height: controlContainer.height - 6

                    onIsActiveChanged: {
                        if (isActive) {
                            controlContainer.indicatorX = x;
                            controlContainer.indicatorWidth = width;
                        }
                    }
                    Component.onCompleted: {
                        if (isActive) {
                            controlContainer.indicatorX = x;
                            controlContainer.indicatorWidth = width;
                        }
                    }
                    onXChanged: {
                        if (isActive)
                            controlContainer.indicatorX = x;
                    }
                    onWidthChanged: {
                        if (isActive)
                            controlContainer.indicatorWidth = width;
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: Chrome.radiusSm
                        color: mouseArea.containsMouse && !isActive ? Chrome.accentTint : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }

                        ThemedText {
                            id: textItem

                            anchors.centerIn: parent
                            text: modelData.text
                            font.weight: isActive ? Font.DemiBold : Font.Normal
                            customSize: Constants.sizeXs + 1
                            color: isActive ? Theme.opaqueBg : (mouseArea.containsMouse ? Theme.fg : Theme.muted)

                            Behavior on color {
                                ColorAnimation { duration: Constants.animFast }
                            }
                        }

                        MouseArea {
                            id: mouseArea

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: root.enabled
                            onClicked: {
                                if (!isActive)
                                    root.activated(modelData.value);
                            }
                        }
                    }
                }
            }
        }
    }
}
