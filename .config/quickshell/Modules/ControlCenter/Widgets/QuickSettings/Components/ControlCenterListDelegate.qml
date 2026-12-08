import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components

Rectangle {
    id: root

    property string titleText: ""
    property string subtitleText: ""
    property string iconName: ""
    property string badgeText: ""
    property bool locked: false
    property bool isActive: false
    property bool canForget: false
    property bool wifiStyle: false
    property bool isConnecting: false
    property string connectLabel: "Connect"
    property string disconnectLabel: "Disconnect"

    signal clicked()
    signal actionClicked()
    signal disconnectClicked()
    signal forgetClicked()

    Layout.fillWidth: true
    implicitWidth: 280
    implicitHeight: 62
    radius: Chrome.radiusLg
    color: root.isActive
        ? Theme.bgAccent
        : (rowHover.hovered ? Theme.bgTertiary : Theme.bgSecondary)
    border.width: Chrome.borderWidth
    border.color: root.isActive
        ? Chrome.accentTintStrong
        : (rowHover.hovered ? Theme.border : Chrome.borderColor)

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

    HoverHandler {
        id: rowHover
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Constants.sizeSm + 2
        anchors.rightMargin: Constants.sizeSm + 2
        spacing: Constants.sizeSm

        Rectangle {
            width: 38
            height: 38
            radius: Chrome.radiusMd
            color: root.isActive ? Theme.accent : Theme.bgTertiary
            border.width: root.isActive ? 0 : Chrome.borderWidth
            border.color: Chrome.borderColor
            Layout.alignment: Qt.AlignVCenter

            SvgIcon {
                anchors.centerIn: parent
                icon: root.iconName
                iconColor: root.isActive ? Theme.bg : Theme.fg
                iconSize: 18
                flat: true
                visible: !root.isConnecting
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: "reload"
                iconColor: root.isActive ? Theme.bg : Theme.accent
                iconSize: 18
                flat: true
                visible: root.isConnecting

                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: Constants.animExpressive * 2
                    loops: Animation.Infinite
                    running: root.isConnecting
                }
            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            RowLayout {
                Layout.fillWidth: true
                spacing: 5

                ThemedText {
                    text: root.titleText
                    color: Theme.fg
                    font.bold: root.isActive
                    customSize: Constants.sizeSm + 1
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                SvgIcon {
                    visible: root.locked
                    icon: "lock"
                    iconSize: 11
                    flat: true
                    iconColor: Theme.muted
                    Layout.alignment: Qt.AlignVCenter
                }

                Rectangle {
                    visible: root.badgeText !== ""
                    implicitWidth: badgeLbl.implicitWidth + Constants.sizeXs * 2 + 2
                    implicitHeight: 18
                    radius: height / 2
                    color: root.isActive ? Chrome.accentTint : Theme.bgTertiary
                    Layout.alignment: Qt.AlignVCenter

                    ThemedText {
                        id: badgeLbl
                        anchors.centerIn: parent
                        text: root.badgeText
                        customSize: Constants.sizeXs
                        font.bold: true
                        font.features: ({ "tnum": 1 })
                        color: root.isActive ? Theme.accent : Theme.muted
                    }
                }
            }

            ThemedText {
                visible: root.subtitleText !== ""
                text: root.subtitleText
                color: root.isActive ? Theme.accent : Theme.muted
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }

        Rectangle {
            id: forgetBtn

            visible: root.canForget
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 32
            implicitHeight: 32
            radius: Chrome.radiusSm
            color: forgetHover.hovered ? Chrome.attentionTint : "transparent"
            border.width: forgetHover.hovered ? Chrome.borderWidth : 0
            border.color: Chrome.attention

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            SvgIcon {
                anchors.centerIn: parent
                icon: "trash"
                iconColor: forgetHover.hovered ? Chrome.attention : Theme.muted
                iconSize: 14
                flat: true
            }

            HoverHandler {
                id: forgetHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                onTapped: root.forgetClicked()
            }
        }

        Rectangle {
            id: actionBtn

            Layout.alignment: Qt.AlignVCenter
            implicitWidth: btnText.implicitWidth + Constants.sizeMd * 2
            implicitHeight: 32
            radius: Chrome.radiusMd
            color: {
                if (root.isConnecting)
                    return Chrome.accentTint;
                if (root.isActive)
                    return btnHover.hovered ? Chrome.attentionTint : Theme.bgSecondary;
                return btnHover.hovered ? Chrome.accentTintStrong : Chrome.accentTint;
            }
            border.width: Chrome.borderWidth
            border.color: {
                if (root.isConnecting)
                    return Chrome.accentTintStrong;
                if (root.isActive)
                    return btnHover.hovered ? Chrome.attention : Chrome.borderColor;
                return Chrome.accentTintStrong;
            }

            Behavior on color {
                ColorAnimation {
                    duration: Constants.animFast
                }
            }

            ThemedText {
                id: btnText
                text: root.isConnecting
                    ? "Working…"
                    : (root.isActive ? root.disconnectLabel : root.connectLabel)
                color: root.isConnecting
                    ? Theme.accent
                    : (root.isActive ? Chrome.attention : Theme.accent)
                customSize: Constants.sizeXs + 1
                font.bold: true
                anchors.centerIn: parent
            }

            HoverHandler {
                id: btnHover
                cursorShape: Qt.PointingHandCursor
            }

            TapHandler {
                enabled: !root.isConnecting
                onTapped: {
                    if (root.isActive)
                        root.disconnectClicked();
                    else
                        root.clicked();
                }
            }
        }
    }
}
