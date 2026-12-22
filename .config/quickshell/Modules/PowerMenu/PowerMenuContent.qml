import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property var widget: null
    property var menuModel: [{
        "id": "lock",
        "label": "Lock",
        "icon": "pixel-lock",
        "command": ["sh", "-c", "sleep 0.3; qs ipc call lockScreen toggle"],
        "confirm": false
    }, {
        "id": "suspend",
        "label": "Suspend",
        "icon": "pixel-moon",
        // Remember whether the sink was already muted, so resuming does not
        // leave the desktop silently muted after a suspend.
        "command": ["sh", "-c", "was=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | grep -q MUTED && echo 1 || echo 0); playerctl pause >/dev/null 2>&1 || true; wpctl set-mute @DEFAULT_AUDIO_SINK@ 1 >/dev/null; systemctl suspend; [ \"$was\" = 1 ] || wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null; exit 0"],
        "confirm": true
    }, {
        "id": "logout",
        "label": "Logout",
        "icon": "pixel-logout",
        "command": ["sh", "-c", "uwsm check is-active >/dev/null 2>&1 && uwsm stop || hyprctl dispatch 'hl.dsp.exit()' || loginctl terminate-session \"$XDG_SESSION_ID\""],
        "confirm": true
    }, {
        "id": "reboot",
        "label": "Reboot",
        "icon": "pixel-reboot",
        "command": ["systemctl", "reboot"],
        "confirm": true,
        "destructive": true
    }, {
        "id": "shutdown",
        "label": "Shutdown",
        "icon": "pixel-power",
        "command": ["systemctl", "poweroff"],
        "confirm": true,
        "destructive": true
    }]
    property int pendingActionIndex: -1
    readonly property bool pendingIsDestructive: root.pendingActionIndex !== -1 && !!root.menuModel[root.pendingActionIndex].destructive
    readonly property var initialFocusItem: pendingActionIndex === -1 ? menuView : confirmMenu
    readonly property int buttonWidth: 80
    readonly property int buttonHeight: 62

    function closeWidget() {
        if (root.widget && typeof root.widget.close === "function")
            root.widget.close();
        else if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        else
            AppState.closeWidget("powerMenu");
    }

    function runAction(index) {
        if (index >= 0 && index < root.menuModel.length) {
            SettingsService.playUiSound("ui-tick");
            let modelData = root.menuModel[index];
            if (modelData.confirm) {
                root.pendingActionIndex = index;
            } else {
                actionProc.command = modelData.command;
                actionProc.startDetached();
                root.closeWidget();
            }
        }
    }

    function resetPowerMenu() {
        root.pendingActionIndex = -1;
        menuView.currentIndex = 0;
        menuView.forceActiveFocus();
    }

    implicitWidth: 448
    implicitHeight: 164
    width: implicitWidth
    height: implicitHeight
    Component.onCompleted: {
        resetPowerMenu();
    }
    onPendingActionIndexChanged: {
        if (pendingActionIndex === -1) {
            menuView.forceActiveFocus();
        } else {
            confirmMenu.currentIndex = 0;
            confirmMenu.forceActiveFocus();
        }
    }

    Process {
        id: actionProc
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        // Top Pause Header
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 28
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                Layout.alignment: Qt.AlignVCenter
                radius: Tokens.radiusSm
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: root.pendingIsDestructive ? Tokens.danger : Tokens.outlineActive

                SvgIcon {
                    anchors.centerIn: parent
                    icon: root.pendingActionIndex !== -1 ? root.menuModel[root.pendingActionIndex].icon : "pixel-power"
                    crisp: true
                    iconSize: 13
                    flat: true
                    iconColor: root.pendingIsDestructive ? Tokens.danger : Tokens.accent
                }
            }

            ThemedText {
                text: "SYSTEM PAUSE"
                customSize: 9
                font.family: Tokens.displayFontFamily
                font.bold: true
                font.letterSpacing: 1
                color: Tokens.textPrimary
            }

            Rectangle {
                implicitWidth: statusTagText.implicitWidth + 8
                implicitHeight: 15
                radius: Tokens.radiusXs
                color: root.pendingIsDestructive ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                border.width: 1
                border.color: root.pendingIsDestructive ? Tokens.danger : Tokens.outlineActive

                ThemedText {
                    id: statusTagText

                    anchors.centerIn: parent
                    text: root.pendingActionIndex !== -1
                        ? (root.pendingIsDestructive ? "DANGER" : "CONFIRM")
                        : "READY"
                    customSize: 8
                    font.family: Tokens.displayFontFamily
                    font.bold: true
                    color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent
                }
            }

            Item { Layout.fillWidth: true }

            ThemedText {
                text: (root.pendingActionIndex === -1 && menuView.currentIndex >= 0 && menuView.currentIndex < root.menuModel.length)
                    ? root.menuModel[menuView.currentIndex].label
                    : ""
                customSize: 10
                font.bold: true
                color: (root.pendingActionIndex === -1 && menuView.currentIndex >= 0 && menuView.currentIndex < root.menuModel.length && root.menuModel[menuView.currentIndex].destructive)
                    ? Tokens.danger
                    : Tokens.accent
            }
        }

        // Recessed Action Well
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Tokens.radiusMd
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: root.pendingIsDestructive ? Tokens.danger : Tokens.outlineStrong
            clip: true

            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

            // 4-corner pixel brackets
            Item {
                anchors.fill: parent
                z: 5
                opacity: 0.6

                Rectangle { x: 4; y: 4; width: 6; height: 2; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; y: 4; width: 2; height: 6; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 6; height: 2; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; y: 4; width: 2; height: 6; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { x: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 6; height: 2; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 4; anchors.bottom: parent.bottom; anchors.bottomMargin: 4; width: 2; height: 6; color: root.pendingIsDestructive ? Tokens.danger : Tokens.accent }
            }

            ActionMenu {
                id: menuView

                anchors.centerIn: parent
                showLabels: true
                crispIcons: true
                itemWidth: root.buttonWidth
                itemHeight: root.buttonHeight
                visible: opacity > 0
                opacity: root.pendingActionIndex === -1 ? 1 : 0
                scale: root.pendingActionIndex === -1 ? 1 : 0.95
                enabled: root.pendingActionIndex === -1
                actionModel: root.menuModel
                onActionTriggered: (index) => {
                    root.runAction(index);
                }
                onEscapePressed: root.closeWidget()

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutBack
                    }
                }
            }

            RowLayout {
                id: confirmView

                anchors.fill: parent
                anchors.margins: 10
                visible: opacity > 0
                opacity: root.pendingActionIndex !== -1 ? 1 : 0
                scale: root.pendingActionIndex !== -1 ? 1 : 0.95
                enabled: root.pendingActionIndex !== -1
                spacing: 10

                Rectangle {
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    Layout.alignment: Qt.AlignVCenter
                    radius: Tokens.radiusSm
                    color: root.pendingIsDestructive ? Tokens.dangerTint : Tokens.surfaceAccentWarm
                    border.width: Tokens.outlineWidth
                    border.color: root.pendingIsDestructive ? Tokens.danger : Tokens.outlineActive

                    SvgIcon {
                        anchors.centerIn: parent
                        icon: root.pendingActionIndex !== -1 ? root.menuModel[root.pendingActionIndex].icon : "pixel-power"
                        crisp: true
                        iconSize: 17
                        flat: true
                        iconColor: root.pendingIsDestructive ? Tokens.danger : Tokens.accent
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 1

                    ThemedText {
                        text: root.pendingIsDestructive ? "CONFIRM ACTION" : "ARE YOU SURE?"
                        customSize: 8
                        font.family: Tokens.displayFontFamily
                        font.bold: true
                        font.letterSpacing: 0.8
                        color: root.pendingIsDestructive ? Tokens.danger : Tokens.textMuted
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: (root.pendingActionIndex !== -1 ? root.menuModel[root.pendingActionIndex].label : "") + " now?"
                        customSize: Constants.sizeMd
                        font.bold: true
                        color: Tokens.textPrimary
                        elide: Text.ElideRight
                    }
                }

                ActionMenu {
                    id: confirmMenu

                    showLabels: true
                    crispIcons: true
                    itemWidth: 70
                    itemHeight: 54
                    actionModel: [{
                        "label": "Cancel",
                        "icon": "pixel-close"
                    }, {
                        "label": "Confirm",
                        "icon": "pixel-check",
                        "destructive": root.pendingIsDestructive
                    }]
                    onActionTriggered: (index) => {
                        SettingsService.playUiSound("ui-tick");
                        if (index === 1) {
                            let modelData = root.menuModel[root.pendingActionIndex];
                            actionProc.command = modelData.command;
                            actionProc.startDetached();
                            root.closeWidget();
                        } else {
                            root.pendingActionIndex = -1;
                        }
                    }
                    onEscapePressed: {
                        SettingsService.playUiSound("ui-tick");
                        root.pendingActionIndex = -1;
                    }
                }

                Behavior on opacity {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutCubic
                    }
                }

                Behavior on scale {
                    NumberAnimation {
                        duration: Constants.animNormal
                        easing.type: Easing.OutBack
                    }
                }
            }
        }

        // Compact Footer Strip
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 20
            spacing: 6

            ThemedText {
                text: "▸"
                customSize: 9
                font.bold: true
                color: Tokens.accent
            }

            KeycapBadge {
                text: "←→"
                compact: true
            }

            ThemedText {
                text: "pick"
                customSize: 9
                color: Tokens.textMuted
            }

            KeycapBadge {
                text: "Enter"
                compact: true
                accent: true
            }

            ThemedText {
                text: root.pendingActionIndex === -1 ? "select" : "confirm"
                customSize: 9
                color: Tokens.textMuted
            }

            Item { Layout.fillWidth: true }

            KeycapBadge {
                text: "Esc"
                compact: true
            }

            ThemedText {
                text: root.pendingActionIndex === -1 ? "close" : "back"
                customSize: 9
                color: Tokens.textMuted
            }
        }
    }
}
