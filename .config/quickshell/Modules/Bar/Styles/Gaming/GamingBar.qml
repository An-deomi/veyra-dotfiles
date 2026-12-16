import QtQuick
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar
import qs.Modules.Bar.Components

Item {
    id: root

    property var notificationService: null

    Rectangle {
        anchors.fill: parent
        color: Tokens.surface0
        radius: 0

        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: Tokens.outlineWidth
            color: Tokens.outlineStrong
        }

    }

    Row {
        id: leftSection

        anchors.left: parent.left
        anchors.leftMargin: Constants.sizeXs
        anchors.verticalCenter: parent.verticalCenter
        height: Constants.size2Xl + 4
        spacing: Constants.sizeXs

        // Badge Gaming Mode
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: Constants.size2Xl
            width: badgeContent.implicitWidth + Constants.sizeLg
            color: Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineContrast
            radius: 0

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    DisplayProfileService.autoActivatedByDaemon = false;
                    DisplayProfileService.gameModeActive = false;
                }
            }

            Row {
                id: badgeContent

                anchors.centerIn: parent
                spacing: 6

                SvgIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "pixel-gamepad"
                    iconSize: Constants.sizeMd
                    iconColor: Tokens.surface0
                    flat: true
                }

                ThemedText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "GAMING"
                    font.bold: true
                    customSize: 11
                    color: Tokens.surface0
                }

            }

        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Tokens.outlineWidth
            height: Constants.sizeLg + 2
            color: Tokens.outlineSubtle
        }

        Workspaces {
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            bgColor: "transparent"
        }

    }

    Rectangle {
        id: centerSection

        anchors.centerIn: parent
        height: Constants.size2Xl + 4
        width: Math.max(70, clockContent.implicitWidth + 24)
        color: AppState.isWidgetOpen("quicknote") ? Tokens.surfaceAccentWarm : (clockMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
        radius: 0
        border.width: Tokens.outlineWidth
        border.color: AppState.isWidgetOpen("quicknote") ? Tokens.outlineActive : Tokens.outlineStrong

        MouseArea {
            id: clockMouse

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            hoverEnabled: true
            onClicked: {
                AppState.toggleWidget("quicknote");
            }
        }

        ClockButton {
            id: clockContent

            anchors.centerIn: parent
        }

    }

    Row {
        id: rightSection

        anchors.right: parent.right
        anchors.rightMargin: Constants.sizeXs
        anchors.verticalCenter: parent.verticalCenter
        height: Constants.size2Xl + 4
        spacing: Constants.sizeXs

        MediaButton {
            anchors.verticalCenter: parent.verticalCenter
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            height: Constants.size2Xl + 4
            width: Math.max(64, statusControlsRow.implicitWidth + 12)
            color: Tokens.surface1
            radius: 0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong

            Row {
                id: statusControlsRow

                anchors.centerIn: parent
                spacing: Constants.size2Xs

                ControlCenterButton {
                    anchors.verticalCenter: parent.verticalCenter
                    notificationService: root.notificationService
                }

                NotificationsButton {
                    anchors.verticalCenter: parent.verticalCenter
                    notificationService: root.notificationService
                }

                SystemTrayGroup {
                    anchors.verticalCenter: parent.verticalCenter
                    hasBackground: false
                    compact: true
                }

            }

        }

        PowerButton {
            anchors.verticalCenter: parent.verticalCenter
            widgetId: "powerMenu"
        }

    }

}
