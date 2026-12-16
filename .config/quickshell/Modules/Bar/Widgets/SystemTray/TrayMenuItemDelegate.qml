import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Item {
    id: itemRoot

    required property var trayMenu
    required property var modelData
    required property int index
    property bool isHovered: itemMouseArea.containsMouse
    property bool isPressed: itemMouseArea.pressed
    readonly property bool isSep: Boolean(modelData && modelData.isSeparator)

    Layout.fillWidth: true
    Layout.fillHeight: false
    Layout.preferredHeight: isSep ? Tokens.outlineWidth : Constants.size3Xl
    implicitWidth: isSep ? 0 : (itemRow.implicitWidth + (Constants.sizeSm * 2))
    implicitHeight: isSep ? Tokens.outlineWidth : Constants.size3Xl
    visible: {
        if (!modelData)
            return false;

        if (modelData.isSeparator)
            return trayMenu ? !trayMenu.isRedundantSeparator(index) : false;

        return Boolean(modelData.text && modelData.text !== "");
    }

    MouseArea {
        id: itemMouseArea

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        visible: Boolean(modelData && !modelData.isSeparator && modelData.enabled)
        onClicked: {
            if (!modelData)
                return ;

            if (modelData.hasChildren) {
                let s = trayMenu.menuStack.slice();
                s.push(modelData);
                trayMenu.menuStack = s;
            } else {
                if (typeof modelData.triggered === "function")
                    modelData.triggered();

                trayMenu.closeRequested();
            }
        }
    }

    Rectangle {
        visible: Boolean(modelData && modelData.isSeparator)
        anchors.fill: parent
        color: Tokens.outlineSubtle
    }

    Rectangle {
        id: itemFace

        visible: !itemRoot.isSep
        x: 0
        y: itemRoot.isPressed ? 1 : 0
        width: parent.width
        height: parent.height
        color: itemRoot.isPressed
            ? Tokens.surfaceAccentWarm
            : (itemRoot.isHovered ? Tokens.surface1 : "transparent")
        radius: Tokens.radiusMd
        border.width: (itemRoot.isPressed || itemRoot.isHovered) ? Tokens.outlineWidth : 0
        border.color: itemRoot.isPressed ? Tokens.outlineActive : Tokens.outlineSubtle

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

        RowLayout {
            id: itemRow

            anchors.fill: parent
            anchors.leftMargin: Constants.sizeSm
            anchors.rightMargin: Constants.sizeSm
            spacing: Constants.sizeSm
            visible: Boolean(modelData && !modelData.isSeparator)

            Item {
                Layout.preferredWidth: trayIcon.status === Image.Ready ? Constants.sizeLg : 0
                Layout.preferredHeight: Constants.sizeLg
                Layout.alignment: Qt.AlignVCenter
                visible: trayIcon.status === Image.Ready

                SvgIcon {
                    id: trayIcon

                    anchors.centerIn: parent
                    iconSize: Constants.sizeLg
                    flat: true
                    iconColor: itemRoot.isHovered ? Tokens.accent : Tokens.textPrimary
                    icon: {
                        if (!modelData || !modelData.icon)
                            return "";

                        try {
                            let ic = modelData.icon;
                            let icStr = ic.toString().trim();
                            if (icStr === "")
                                return "";

                            if (icStr.indexOf("://") !== -1 || icStr.startsWith("/"))
                                return icStr;

                            return "image://icon/" + icStr + "?fallback=false";
                        } catch (e) {
                            return "";
                        }
                    }

                    Behavior on iconColor {
                        ColorAnimation {
                            duration: Constants.animFast
                        }

                    }

                }

            }

            ThemedText {
                Layout.fillWidth: true
                text: (modelData && modelData.text) ? modelData.text : ""
                font.weight: itemRoot.isHovered ? Font.DemiBold : Font.Normal
                color: (modelData && modelData.enabled) ? Tokens.textPrimary : Tokens.textMuted
                elide: Text.ElideRight
            }

            SvgIcon {
                icon: "pixel-check"
                crisp: true
                visible: Boolean(modelData && modelData.checkState === Qt.Checked)
                iconColor: Tokens.accent
                iconSize: Constants.sizeXs
                flat: true
            }

            SvgIcon {
                id: subChevron

                icon: "pixel-chevron-right"
                crisp: true
                visible: Boolean(modelData && modelData.hasChildren)
                iconColor: itemRoot.isHovered ? Tokens.accent : Tokens.textMuted
                iconSize: Constants.sizeXs
                flat: true

                transform: Translate {
                    x: itemRoot.isHovered ? 2.5 : 0

                    Behavior on x {
                        NumberAnimation {
                            duration: Constants.animFast
                            easing.type: Easing.OutQuad
                        }

                    }

                }

                Behavior on iconColor {
                    ColorAnimation {
                        duration: Constants.animFast
                    }

                }

            }

        }
    }

}
