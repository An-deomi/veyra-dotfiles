import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.Core
import qs.Core.Components
import qs.Core.Services

RowLayout {
    id: playerControls

    property int currentLoopState: 0
    property bool isShuffleActive: false

    Layout.fillWidth: true
    Layout.topMargin: 2
    spacing: 0

    // Shuffle pill
    Item {
        implicitWidth: 32
        implicitHeight: 34
        opacity: MprisService.activePlayer !== null ? 1.0 : 0.45

        Rectangle {
            visible: playerControls.isShuffleActive || shuffleMouse.containsMouse
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: (shuffleMouse.pressed && MprisService.activePlayer !== null) ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: playerControls.isShuffleActive
                ? Tokens.surfaceAccentWarm
                : (shuffleMouse.containsMouse ? Tokens.surface1 : "transparent")
            border.width: (playerControls.isShuffleActive || shuffleMouse.containsMouse) ? Tokens.outlineWidth : 0
            border.color: playerControls.isShuffleActive ? Tokens.outlineActive : Tokens.outlineSubtle

            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-shuffle"
                crisp: true
                iconSize: 15
                flat: true
                iconColor: playerControls.isShuffleActive
                    ? Tokens.accent
                    : (shuffleMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
            }
        }

        MouseArea {
            id: shuffleMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: MprisService.activePlayer !== null
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: MprisService.toggleShuffle()
        }
    }

    Item { Layout.fillWidth: true }

    // Previous pill
    Item {
        implicitWidth: 34
        implicitHeight: 36
        opacity: MprisService.activePlayer !== null ? 1.0 : 0.45

        Rectangle {
            visible: prevMouse.containsMouse
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: (prevMouse.pressed && MprisService.activePlayer !== null) ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: prevMouse.containsMouse ? Tokens.surface1 : "transparent"
            border.width: prevMouse.containsMouse ? Tokens.outlineWidth : 0
            border.color: Tokens.outlineStrong

            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-prev"
                crisp: true
                iconSize: 16
                flat: true
                iconColor: prevMouse.containsMouse ? Tokens.accent : Tokens.textPrimary
            }
        }

        MouseArea {
            id: prevMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: MprisService.activePlayer !== null
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (MprisService.activePlayer)
                    MprisService.activePlayer.previous();
            }
        }
    }

    Item { Layout.fillWidth: true }

    // PROMINENT NEO-CARTOON PLAY / PAUSE BUTTON
    Item {
        implicitWidth: 42
        implicitHeight: 42

        Rectangle {
            x: 0
            y: Tokens.buttonShadowOffset
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: playHover.pressed ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
            radius: Tokens.radiusMd
            color: playHover.pressed ? Qt.darker(Tokens.accent, 1.12) : Tokens.accent
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineContrast

            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: MprisService.isPlaying ? "pixel-pause" : "pixel-play"
                crisp: true
                iconSize: 18
                iconColor: Tokens.surface0
                flat: true
            }
        }

        MouseArea {
            id: playHover

            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (MprisService.activePlayer !== null) {
                    if (mouse.button === Qt.LeftButton)
                        MprisService.activePlayer.togglePlaying();
                    else if (mouse.button === Qt.RightButton)
                        MprisService.killConfiguredPlayer();
                } else {
                    MprisService.launchPlayer();
                }
            }
        }
    }

    Item { Layout.fillWidth: true }

    // Next pill
    Item {
        implicitWidth: 34
        implicitHeight: 36
        opacity: MprisService.activePlayer !== null ? 1.0 : 0.45

        Rectangle {
            visible: nextMouse.containsMouse
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: (nextMouse.pressed && MprisService.activePlayer !== null) ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: nextMouse.containsMouse ? Tokens.surface1 : "transparent"
            border.width: nextMouse.containsMouse ? Tokens.outlineWidth : 0
            border.color: Tokens.outlineStrong

            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: "pixel-next"
                crisp: true
                iconSize: 16
                flat: true
                iconColor: nextMouse.containsMouse ? Tokens.accent : Tokens.textPrimary
            }
        }

        MouseArea {
            id: nextMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: MprisService.activePlayer !== null
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                if (MprisService.activePlayer)
                    MprisService.activePlayer.next();
            }
        }
    }

    Item { Layout.fillWidth: true }

    // Loop pill
    Item {
        implicitWidth: 32
        implicitHeight: 34
        opacity: MprisService.activePlayer !== null ? 1.0 : 0.45

        Rectangle {
            visible: playerControls.currentLoopState !== 0 || loopMouse.containsMouse
            x: 0
            y: 2
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: Tokens.hardShadowColor
        }

        Rectangle {
            x: 0
            y: (loopMouse.pressed && MprisService.activePlayer !== null) ? Tokens.pressShiftY : 0
            width: parent.width
            height: Math.max(0, parent.height - 2)
            radius: Tokens.radiusSm
            color: playerControls.currentLoopState !== 0
                ? Tokens.surfaceAccentWarm
                : (loopMouse.containsMouse ? Tokens.surface1 : "transparent")
            border.width: (playerControls.currentLoopState !== 0 || loopMouse.containsMouse) ? Tokens.outlineWidth : 0
            border.color: playerControls.currentLoopState !== 0 ? Tokens.outlineActive : Tokens.outlineSubtle

            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }

            SvgIcon {
                anchors.centerIn: parent
                icon: playerControls.currentLoopState === 1 ? "pixel-loop-once" : "pixel-loop"
                crisp: true
                iconSize: 15
                flat: true
                iconColor: playerControls.currentLoopState !== 0
                    ? Tokens.accent
                    : (loopMouse.containsMouse ? Tokens.accent : Tokens.textPrimary)
            }
        }

        MouseArea {
            id: loopMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: MprisService.activePlayer !== null
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: MprisService.cycleLoop()
        }
    }
}
