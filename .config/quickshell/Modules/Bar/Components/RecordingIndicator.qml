import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property int animationDuration: HyprlandService.enableAnimations ? Constants.animExpressive : 0
    property int customHeight: 0
    readonly property int actualHeight: customHeight > 0 ? customHeight : SettingsService.barWidgetHeight
    readonly property var easeCurve: [0.25, 0.1, 0.25, 1, 1, 1]
    readonly property var overshotCurve: [0.13, 0.99, 0.29, 1.05, 1, 1]

    implicitWidth: contentRow.implicitWidth + 24
    implicitHeight: actualHeight
    Layout.preferredWidth: implicitWidth
    Layout.preferredHeight: actualHeight
    visible: opacity > 0.001
    clip: true

    states: [
        State {
            name: "running"
            when: RecorderService.running
            PropertyChanges { target: root; Layout.preferredWidth: container.width; opacity: 1 }
        },
        State {
            name: "hidden"
            when: !RecorderService.running
            PropertyChanges { target: root; Layout.preferredWidth: 0; opacity: 0 }
        }
    ]

    transitions: [
        Transition {
            from: "hidden"
            to: "running"
            NumberAnimation { property: "Layout.preferredWidth"; duration: Constants.animNormal; easing.type: Easing.OutQuint }
            NumberAnimation { property: "opacity"; duration: Constants.animFast; easing.type: Easing.Linear }
        },
        Transition {
            from: "running"
            to: "hidden"
            NumberAnimation { property: "Layout.preferredWidth"; duration: Constants.animNormal; easing.type: Easing.OutQuint }
            NumberAnimation { property: "opacity"; duration: Constants.animFast; easing.type: Easing.Linear }
        }
    ]

    Item {
        anchors.fill: parent
        clip: true

        Item {
            id: container
            width: innerRect.width
            height: root.actualHeight
            anchors.centerIn: parent

            Rectangle {
                x: 0
                y: 2
                width: innerRect.width
                height: Math.max(0, parent.height - 2)
                radius: innerRect.radius
                antialiasing: !Tokens.pixelMode
                color: Tokens.hardShadowColor
            }

            Rectangle {
                id: innerRect
                property bool isHovered: pauseMouse.containsMouse || stopMouse.containsMouse
                property bool isPressed: pauseMouse.pressed || stopMouse.pressed
                x: 0
                y: isPressed ? 1 : 0
                width: contentRow.implicitWidth + 16
                height: Math.max(0, parent.height - 2)
                color: isHovered ? Tokens.surface2 : Tokens.surface1
                border.width: Tokens.outlineWidth
                border.color: RecorderService.paused ? Tokens.outlineActive : Tokens.danger
                radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : height / 2
                antialiasing: !Tokens.pixelMode

                Behavior on y {
                    NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic }
                }

                Behavior on color {
                    ColorAnimation { duration: Constants.animFast }
                }

                Row {
                    id: contentRow
                    anchors.centerIn: parent
                    spacing: Constants.sizeXs

                    Rectangle {
                        width: Constants.sizeXs
                        height: Constants.sizeXs
                        radius: Tokens.pixelMode ? 0 : height / 2
                        antialiasing: !Tokens.pixelMode
                        color: RecorderService.paused ? Tokens.accent : Tokens.danger
                        anchors.verticalCenter: parent.verticalCenter

                        SequentialAnimation on opacity {
                            running: RecorderService.running && !RecorderService.paused
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.3; duration: Constants.animFast + 50; easing.type: Easing.OutSine }
                            NumberAnimation { to: 1; duration: Constants.animFast + 50; easing.type: Easing.InSine }
                            PauseAnimation { duration: Constants.animExpressive + 100 }
                        }
                    }

                    ThemedText {
                        text: RecorderService.paused ? ("PAUSED " + RecorderService.formattedTime()) : RecorderService.formattedTime()
                        color: Tokens.textPrimary
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Rectangle {
                        id: pauseButton
                        width: Math.max(16, innerRect.height - 6)
                        height: Math.max(16, innerRect.height - 6)
                        radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : height / 2
                        antialiasing: !Tokens.pixelMode
                        color: pauseMouse.containsMouse ? Tokens.accent : Tokens.surface2
                        border.width: Tokens.outlineWidth
                        border.color: pauseMouse.containsMouse ? Tokens.outlineContrast : Tokens.outlineSubtle
                        anchors.verticalCenter: parent.verticalCenter

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: RecorderService.paused ? "pixel-play" : "pixel-pause"
                            crisp: true
                            iconColor: pauseMouse.containsMouse ? Tokens.surface0 : Tokens.textPrimary
                            iconSize: Constants.sizeSm
                            flat: true
                        }

                        MouseArea {
                            id: pauseMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: RecorderService.togglePause()
                        }
                    }

                    Rectangle {
                        id: stopButton
                        width: Math.max(16, innerRect.height - 6)
                        height: Math.max(16, innerRect.height - 6)
                        radius: (Tokens.pixelMode || DisplayProfileService.gameModeActive) ? 0 : height / 2
                        antialiasing: !Tokens.pixelMode
                        color: stopMouse.containsMouse ? Tokens.danger : Tokens.dangerTint
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.danger
                        anchors.verticalCenter: parent.verticalCenter

                        SvgIcon {
                            anchors.centerIn: parent
                            icon: "pixel-stop"
                            crisp: true
                            iconColor: stopMouse.containsMouse ? Tokens.surface0 : Tokens.danger
                            iconSize: Constants.sizeSm
                            flat: true
                        }

                        MouseArea {
                            id: stopMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: RecorderService.stop()
                        }
                    }
                }
            }
        }
    }
}
