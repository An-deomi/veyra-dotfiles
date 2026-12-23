import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

ListView {
    id: root

    property var actionModel: []
    property bool showLabels: false
    property bool crispIcons: false
    property int itemWidth: showLabels ? 76 : 64
    property int itemHeight: showLabels ? 58 : Constants.size5Xl

    signal actionTriggered(int index)
    signal escapePressed()

    Layout.alignment: Qt.AlignHCenter
    Layout.preferredWidth: itemWidth * actionModel.length
    Layout.preferredHeight: itemHeight
    currentIndex: 0
    width: itemWidth * actionModel.length
    height: itemHeight
    orientation: ListView.Horizontal
    spacing: 0
    model: actionModel
    clip: true
    focus: true
    keyNavigationEnabled: false
    highlightFollowsCurrentItem: true
    highlightMoveDuration: Constants.animNormal
    Keys.onPressed: function(event) {
        if (actionModel.length === 0)
            return ;
        if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab) {
            currentIndex = (currentIndex + 1) % actionModel.length;
            event.accepted = true;
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) {
            currentIndex = (currentIndex - 1 + actionModel.length) % actionModel.length;
            event.accepted = true;
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.actionTriggered(currentIndex);
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            root.escapePressed();
            event.accepted = true;
        }
    }

    QQC2.ScrollBar.horizontal: QQC2.ScrollBar {
        policy: QQC2.ScrollBar.AlwaysOff
        active: true
    }

    highlight: Item {
        width: root.itemWidth
        height: root.itemHeight
        z: 1

        readonly property var curItem: (root.currentIndex >= 0 && root.currentIndex < root.actionModel.length)
            ? root.actionModel[root.currentIndex]
            : null
        readonly property bool isDestructive: !!(curItem && curItem.destructive)

        // Hard-offset shadow
        Rectangle {
            x: 3
            y: 3 + Tokens.buttonShadowOffset
            width: Math.max(0, parent.width - 8)
            height: Math.max(0, parent.height - 8)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 3
            y: 3
            width: Math.max(0, parent.width - 8)
            height: Math.max(0, parent.height - 8)
            radius: Tokens.radiusMd
            color: parent.isDestructive ? Tokens.danger : Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineContrast

            transform: Translate {
                y: (root.currentItem && root.currentItem._pressed) ? Tokens.pressShiftY : 0

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.pressDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Behavior on color { ColorAnimation { duration: Constants.animFast } }
        }
    }

    delegate: Item {
        id: delegateRoot

        readonly property bool isCurrent: root.currentIndex === index
        readonly property bool isDestructive: !!(modelData && modelData.destructive)
        readonly property bool _pressed: tapHandler.pressed
        readonly property color activeContentColor: delegateRoot.isCurrent
            ? Tokens.surface0
            : (hoverHandler.hovered ? (delegateRoot.isDestructive ? Tokens.danger : Tokens.accent) : Tokens.textPrimary)

        width: root.itemWidth
        height: root.itemHeight
        z: 2

        Item {
            anchors.fill: parent

            transform: Translate {
                y: tapHandler.pressed ? Tokens.pressShiftY : 0

                Behavior on y {
                    NumberAnimation {
                        duration: Tokens.pressDuration
                        easing.type: Easing.OutCubic
                    }
                }
            }

            Rectangle {
                x: 3
                y: 3
                width: Math.max(0, parent.width - 8)
                height: Math.max(0, parent.height - 8)
                radius: Tokens.radiusMd
                color: hoverHandler.hovered && !delegateRoot.isCurrent
                    ? (delegateRoot.isDestructive ? Tokens.dangerTint : Tokens.surfaceAccentWarm)
                    : "transparent"
                border.width: hoverHandler.hovered && !delegateRoot.isCurrent ? Tokens.outlineWidth : 0
                border.color: delegateRoot.isDestructive ? Tokens.danger : Tokens.outlineStrong
            }

            Column {
                anchors.centerIn: parent
                spacing: 4
                visible: root.showLabels

                SvgIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    icon: modelData.icon
                    crisp: root.crispIcons
                    iconColor: delegateRoot.activeContentColor
                    iconSize: 20
                    flat: true

                    Behavior on iconColor {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }
                }

                ThemedText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: modelData.shortLabel || modelData.label || ""
                    customSize: 10
                    font.weight: delegateRoot.isCurrent ? Font.Bold : Font.DemiBold
                    color: delegateRoot.activeContentColor

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }
                }
            }

            SvgIcon {
                visible: !root.showLabels
                icon: modelData.icon
                crisp: root.crispIcons
                iconColor: delegateRoot.activeContentColor
                iconSize: 20
                flat: true
                anchors.centerIn: parent

                Behavior on iconColor {
                    ColorAnimation {
                        duration: Constants.animFast
                    }
                }
            }
        }

        ThemedTooltip {
            text: modelData.label
            visible: !root.showLabels && hoverHandler.hovered
        }

        HoverHandler {
            id: hoverHandler

            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: {
                if (hovered)
                    root.currentIndex = index;
            }
        }

        TapHandler {
            id: tapHandler

            onTapped: {
                root.currentIndex = index;
                root.actionTriggered(index);
            }
        }
    }
}
