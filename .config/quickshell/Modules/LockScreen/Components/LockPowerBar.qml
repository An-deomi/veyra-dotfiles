import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Neo-Cartoon bottom-right lock-screen power pill bar with 2-click confirmation.
Item {
    id: root

    property bool previewMode: false
    property string armedAction: ""

    signal actionAboutToRun(string actionId)

    readonly property var actions: [
        {
            "id": "suspend",
            "label": "Suspend",
            "icon": "pixel-moon",
            "destructive": false,
            "command": [
                "sh", "-c",
                "was=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | grep -q MUTED && echo 1 || echo 0); " +
                "playerctl pause >/dev/null 2>&1 || true; " +
                "wpctl set-mute @DEFAULT_AUDIO_SINK@ 1 >/dev/null; " +
                "systemctl suspend; " +
                "[ \"$was\" = 1 ] || wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null; exit 0"
            ]
        },
        {
            "id": "reboot",
            "label": "Reboot",
            "icon": "pixel-reboot",
            "destructive": true,
            "command": ["systemctl", "reboot"]
        },
        {
            "id": "poweroff",
            "label": "Power Off",
            "icon": "pixel-power",
            "destructive": true,
            "command": ["systemctl", "poweroff"]
        }
    ]

    function resetArmed() {
        confirmResetTimer.stop();
        root.armedAction = "";
    }

    function triggerAction(item) {
        if (root.previewMode || !item)
            return;
        SettingsService.playUiSound("ui-tick");
        if (root.armedAction === item.id) {
            root.resetArmed();
            root.actionAboutToRun(item.id);
            Quickshell.execDetached(item.command);
        } else {
            root.armedAction = item.id;
            confirmResetTimer.restart();
        }
    }

    implicitWidth: pillRow.implicitWidth + 16
    implicitHeight: 41
    width: implicitWidth
    height: implicitHeight

    Timer {
        id: confirmResetTimer

        interval: 3000
        repeat: false
        onTriggered: root.armedAction = ""
    }

    // Hard offset Neo-Cartoon shadow
    Rectangle {
        x: 0
        y: 3
        width: parent.width
        height: 38
        radius: Tokens.radiusPill
        color: Tokens.hardShadowColor
    }

    // Main pill container
    Rectangle {
        x: 0
        y: 0
        width: parent.width
        height: 38
        radius: Tokens.radiusPill
        color: Tokens.surface0
        border.width: Tokens.outlineWidth
        border.color: root.armedAction !== "" ? Tokens.outlineActive : Tokens.outlineStrong

        RowLayout {
            id: pillRow

            anchors.centerIn: parent
            spacing: 6

            Repeater {
                model: root.actions

                delegate: Rectangle {
                    id: actionPill

                    required property var modelData
                    readonly property bool armed: root.armedAction === modelData.id
                    readonly property bool destructive: Boolean(modelData.destructive)

                    implicitWidth: btnContent.implicitWidth + 16
                    height: 28
                    radius: Tokens.radiusPill
                    color: armed
                        ? (destructive ? Tokens.danger : Tokens.accent)
                        : (pillMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                    border.width: 1
                    border.color: armed
                        ? Tokens.outlineContrast
                        : (pillMouse.containsMouse
                            ? (destructive ? Tokens.danger : Tokens.accent)
                            : Tokens.outlineSubtle)

                    Behavior on color {
                        ColorAnimation {
                            duration: Constants.animFast
                        }
                    }

                    RowLayout {
                        id: btnContent

                        anchors.centerIn: parent
                        spacing: 5

                        SvgIcon {
                            icon: actionPill.modelData.icon
                            iconSize: 13
                            crisp: true
                            flat: true
                            iconColor: actionPill.armed
                                ? Tokens.surface0
                                : (actionPill.destructive && pillMouse.containsMouse ? Tokens.danger : Tokens.textPrimary)
                        }

                        ThemedText {
                            text: actionPill.armed ? "Confirm?" : actionPill.modelData.label
                            customSize: 10
                            font.family: Tokens.displayFontFamily
                            font.bold: true
                            color: actionPill.armed
                                ? Tokens.surface0
                                : (actionPill.destructive && pillMouse.containsMouse ? Tokens.danger : Tokens.textPrimary)
                        }
                    }

                    MouseArea {
                        id: pillMouse

                        anchors.fill: parent
                        enabled: !root.previewMode
                        hoverEnabled: !root.previewMode
                        cursorShape: root.previewMode ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: root.triggerAction(actionPill.modelData)
                    }
                }
            }
        }
    }
}
