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
        implicitHeight: 38
        implicitWidth: row.implicitWidth + 8
        radius: Tokens.radiusMd
        color: Tokens.surface0
        border.width: Tokens.outlineWidth
        border.color: controlContainer.activeFocus ? Tokens.outlineActive : Tokens.outlineSubtle
        opacity: root.enabled ? 1 : 0.45
        activeFocusOnTab: root.enabled

        Behavior on border.color {
            ColorAnimation { duration: Constants.animFast }
        }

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

        // Active pill hard-offset shadow
        Rectangle {
            x: controlContainer.indicatorX + 4
            y: 5
            width: Math.max(0, controlContainer.indicatorWidth)
            height: controlContainer.height - 10
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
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

        // Active pill chunky accent face
        Rectangle {
            id: activeIndicator

            x: controlContainer.indicatorX + 4
            y: 3
            width: Math.max(0, controlContainer.indicatorWidth)
            height: controlContainer.height - 10
            radius: Tokens.radiusSm
            color: Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineContrast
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

            y: 3
            height: controlContainer.height - 8
            x: 4

            Repeater {
                model: root.model

                delegate: Item {
                    id: segItem

                    required property var modelData
                    readonly property bool isActive: root.currentValue === modelData.value

                    width: Math.max(50, textItem.implicitWidth + 18)
                    height: controlContainer.height - 10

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
                        radius: Tokens.radiusSm
                        color: mouseArea.containsMouse && !segItem.isActive ? Tokens.surfaceAccentWarm : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: Constants.animFast }
                        }

                        ThemedText {
                            id: textItem

                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: mouseArea.pressed && !segItem.isActive ? 1 : 0
                            text: segItem.modelData.text
                            font.weight: segItem.isActive ? Font.Bold : Font.DemiBold
                            customSize: Constants.sizeXs + 1
                            color: segItem.isActive
                                ? Tokens.surface0
                                : (mouseArea.containsMouse ? Tokens.textPrimary : Tokens.textMuted)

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
                                if (!segItem.isActive)
                                    root.activated(segItem.modelData.value);
                            }
                        }
                    }
                }
            }
        }
    }
}
