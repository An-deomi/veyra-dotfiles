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
        "icon": "lock",
        "command": ["sh", "-c", "sleep 0.3; qs ipc call lockScreen toggle"],
        "confirm": false
    }, {
        "id": "suspend",
        "label": "Suspend",
        "icon": "moon",
        // Remember whether the sink was already muted, so resuming does not
        // leave the desktop silently muted after a suspend.
        "command": ["sh", "-c", "was=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ | grep -q MUTED && echo 1 || echo 0); playerctl pause >/dev/null 2>&1 || true; wpctl set-mute @DEFAULT_AUDIO_SINK@ 1 >/dev/null; systemctl suspend; [ \"$was\" = 1 ] || wpctl set-mute @DEFAULT_AUDIO_SINK@ 0 >/dev/null; exit 0"],
        "confirm": true
    }, {
        "id": "logout",
        "label": "Logout",
        "icon": "logout",
        "command": ["sh", "-c", "uwsm check is-active >/dev/null 2>&1 && uwsm stop || hyprctl dispatch 'hl.dsp.exit()' || loginctl terminate-session \"$XDG_SESSION_ID\""],
        "confirm": true
    }, {
        "id": "reboot",
        "label": "Reboot",
        "icon": "reload",
        "command": ["systemctl", "reboot"],
        "confirm": true,
        "destructive": true
    }, {
        "id": "shutdown",
        "label": "Shutdown",
        "icon": "power",
        "command": ["systemctl", "poweroff"],
        "confirm": true,
        "destructive": true
    }]
    property int pendingActionIndex: -1
    readonly property bool pendingIsDestructive: root.pendingActionIndex !== -1 && !!root.menuModel[root.pendingActionIndex].destructive
    readonly property var initialFocusItem: pendingActionIndex === -1 ? menuView : confirmMenu
    readonly property int buttonWidth: 76
    readonly property int buttonHeight: 58

    function closeWidget() {
        if (root.widget && typeof root.widget.close === "function")
            root.widget.close();
        else if (root.widget && root.widget.close !== undefined)
            root.widget.close();
        else if (root.widget && root.widget.isOpen !== undefined)
            root.widget.isOpen = false;
        AppState.activeWidget = "";
    }

    function runAction(index) {
        if (index >= 0 && index < root.menuModel.length) {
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

    implicitWidth: buttonWidth * root.menuModel.length
    implicitHeight: buttonHeight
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

    ActionMenu {
        id: menuView

        anchors.fill: parent
        showLabels: true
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
        visible: opacity > 0
        opacity: root.pendingActionIndex !== -1 ? 1 : 0
        scale: root.pendingActionIndex !== -1 ? 1 : 0.95
        enabled: root.pendingActionIndex !== -1
        spacing: 0

        Rectangle {
            Layout.leftMargin: Constants.sizeMd
            Layout.rightMargin: Constants.sizeSm
            Layout.preferredWidth: 34
            Layout.preferredHeight: 34
            Layout.alignment: Qt.AlignVCenter
            radius: Chrome.radiusMd
            color: root.pendingIsDestructive ? Chrome.attentionTint : Chrome.accentTint
            border.width: Chrome.borderWidth
            border.color: root.pendingIsDestructive ? Chrome.attention : Chrome.accentTintStrong

            SvgIcon {
                anchors.centerIn: parent
                icon: root.pendingActionIndex !== -1 ? root.menuModel[root.pendingActionIndex].icon : "power"
                iconSize: 16
                flat: true
                iconColor: root.pendingIsDestructive ? Chrome.attention : Theme.accent
            }
        }

        ThemedText {
            text: "Confirm " + (root.pendingActionIndex !== -1 ? root.menuModel[root.pendingActionIndex].label : "") + "?"
            font.bold: true
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignLeft
        }

        ActionMenu {
            id: confirmMenu

            actionModel: [{
                "label": "Cancel",
                "icon": "x"
            }, {
                "label": "Confirm",
                "icon": "check",
                "destructive": root.pendingIsDestructive
            }]
            onActionTriggered: (index) => {
                if (index === 1) {
                    let modelData = root.menuModel[root.pendingActionIndex];
                    actionProc.command = modelData.command;
                    actionProc.startDetached();
                    root.closeWidget();
                } else {
                    root.pendingActionIndex = -1;
                }
            }
            onEscapePressed: root.pendingActionIndex = -1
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
