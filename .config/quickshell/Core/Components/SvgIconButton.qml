import QtQuick
import QtQuick.Controls.impl
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Services

Rectangle {
    id: root

    property string icon: ""
    property int iconSize: Constants.sizeLg
    property bool flat: false
    property bool isActive: false
    property color bgColor: isActive ? Theme.accent : (flat ? "transparent" : Tokens.surface1)
    property color iconColor: isActive ? Theme.fg : Theme.fg
    property color hoverColor: "transparent"
    property alias hovered: mouseArea.containsMouse
    property string textIcon: ""
    property int textIconSize: 0
    property bool disabled: false
    property bool useCustomWidth: false
    property bool useOriginalColors: false
    property bool crisp: false
    readonly property bool _effectiveCrisp: root.crisp || (typeof root.icon === "string" && root.icon.startsWith("pixel-"))
    readonly property int scaledIconSize: Math.round(iconSize * SettingsService.fontScale)
    readonly property int scaledTextIconSize: Math.round(textIconSize * SettingsService.fontScale)
    property int padding: Constants.sizeSm
    property int contentAlignment: Qt.AlignHCenter
    property string tooltipText: ""
    property string accessibleName: ""

    signal clicked(var mouse)

    activeFocusOnTab: !root.disabled
    Accessible.role: Accessible.Button
    Accessible.name: root.accessibleName !== "" ? root.accessibleName : (root.tooltipText !== "" ? root.tooltipText : (root.textIcon !== "" ? root.textIcon : root.icon))

    Keys.onSpacePressed: (event) => {
        if (!root.disabled) {
            root.clicked(null);
            event.accepted = true;
        }
    }
    Keys.onReturnPressed: (event) => {
        if (!root.disabled) {
            root.clicked(null);
            event.accepted = true;
        }
    }
    Keys.onEnterPressed: (event) => {
        if (!root.disabled) {
            root.clicked(null);
            event.accepted = true;
        }
    }

    color: {
        if (disabled)
            return flat ? "transparent" : Tokens.surface1;

        if (mouseArea.pressed || mouseArea.containsMouse)
            return isActive ? Theme.accent : (flat ? Theme.bgSecondary : Tokens.surface2);

        return bgColor;
    }
    border.width: root.activeFocus ? Tokens.outlineWidth : (root.flat ? 0 : Tokens.outlineWidth)
    border.color: root.activeFocus ? Tokens.focusRing : (root.flat ? "transparent" : (isActive ? Tokens.outlineContrast : (mouseArea.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle)))
    scale: disabled ? 1 : (mouseArea.pressed ? Tokens.pressScale : 1)
    radius: Tokens.pixelMode ? 0 : height / 2
    implicitWidth: useCustomWidth ? container.width + Constants.sizeLg * 2 : scaledIconSize + padding * 2
    implicitHeight: (scaledIconSize) + padding * 2

    RowLayout {
        id: container

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: root.contentAlignment === Qt.AlignLeft ? parent.left : undefined
        anchors.leftMargin: root.contentAlignment === Qt.AlignLeft ? Constants.sizeLg : 0
        anchors.horizontalCenter: root.contentAlignment === Qt.AlignHCenter ? parent.horizontalCenter : undefined
        spacing: Constants.size2Xs

        Item {
            implicitWidth: root.scaledIconSize
            implicitHeight: root.scaledIconSize
            Layout.alignment: Qt.AlignVCenter | Qt.AlignHCenter

            ColorImage {
                id: iconImage

                asynchronous: true

                readonly property color targetColor: {
                    if (disabled)
                        return Theme.muted;

                    if (mouseArea.containsMouse && root.hoverColor.a !== 0)
                        return root.hoverColor;

                    return root.iconColor;
                }

                anchors.fill: parent
                source: root.icon ? `${Quickshell.shellDir}/assets/${root.icon}.svg` : ""
                sourceSize.width: root.scaledIconSize
                sourceSize.height: root.scaledIconSize
                smooth: !root._effectiveCrisp
                mipmap: !root._effectiveCrisp
                defaultColor: "transparent"
                color: root.useOriginalColors ? "transparent" : Qt.rgba(targetColor.r, targetColor.g, targetColor.b, 1)
                opacity: root.useOriginalColors ? 1.0 : targetColor.a
                scale: disabled ? 1 : mouseArea.containsMouse ? 1.15 : 1

                Behavior on scale {
                    NumberAnimation {
                        duration: Constants.animFast
                        easing.type: Easing.OutQuint
                    }

                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animNormal
                    }

                }

            }

        }

        ThemedText {
            id: textLabel

            visible: root.textIcon !== ""
            text: root.textIcon
            customSize: root.textIconSize
            color: {
                if (disabled)
                    return Theme.muted;

                return Theme.fg;
            }
        }

    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: disabled ? Qt.ArrowCursor : Qt.PointingHandCursor
        onClicked: (mouse) => {
            if (!root.disabled)
                root.clicked(mouse);

        }
    }

    Behavior on color {
        ColorAnimation {
            duration: Constants.animNormal
        }

    }

    Behavior on border.color {
        ColorAnimation {
            duration: Constants.animFast
        }

    }

    Behavior on scale {
        NumberAnimation {
            duration: Tokens.pressDuration
            easing.type: Easing.OutCubic
        }

    }

    ThemedTooltip {
        visible: root.tooltipText !== "" && root.hovered
        text: root.tooltipText
    }

}
