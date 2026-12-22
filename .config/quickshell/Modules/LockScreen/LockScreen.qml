import "./Components"
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

Item {
    id: root

    property string typedPassword: ""
    property bool pausedDirectScanout: false
    property bool lastSyncedLocked: false

    function syncLockState(isLocked) {
        const lockedNow = Boolean(isLocked);
        if (root.lastSyncedLocked === lockedNow)
            return;
        root.lastSyncedLocked = lockedNow;
        AppState.screenLocked = lockedNow;
        SystemStats.active = lockedNow;
        SettingsService.playUiSound(lockedNow ? "lock" : "unlock");
        if (lockedNow) {
            root.typedPassword = "";
            if (DisplayProfileService.gameModeActive) {
                root.pausedDirectScanout = true;
                root.setDirectScanout(false);
            }
        } else if (root.pausedDirectScanout) {
            root.pausedDirectScanout = false;
            if (DisplayProfileService.gameModeActive)
                root.setDirectScanout(true);
        }
    }

    function unlockSession() {
        lockManager.locked = false;
        // Quickshell 0.3.2 omits lockStateChanged on unlock; sync explicitly.
        root.syncLockState(false);
    }

    Process {
        id: directScanoutProc
    }

    function setDirectScanout(enabled) {
        if (XdgPaths.safeTestMode)
            return;
        const val = enabled ? 1 : 0;
        directScanoutProc.running = false;
        directScanoutProc.command = ["hyprctl", "eval", "hl.config({ render = { direct_scanout = " + val + " } })"];
        directScanoutProc.running = true;
    }

    LockScreenIpcController {
        id: ipcController

        onLockRequested: {
            if (!lockManager.locked) {
                AppState.closeAllWidgets();
                AppState.screenLocked = true;
                ipcController.reset();
                lockManager.locked = true;
                if (!lockManager.locked)
                    AppState.screenLocked = false;
                else
                    root.syncLockState(true);
            } else {
                ipcController.refocusRequested();
            }
        }
    }

    Component.onCompleted: {
        root.lastSyncedLocked = lockManager.locked;
        SystemStats.active = lockManager.locked;
        AppState.screenLocked = lockManager.locked;
    }
    Component.onDestruction: {
        root.lastSyncedLocked = false;
        AppState.screenLocked = false;
        SystemStats.active = false;
    }

    WlSessionLock {
        id: lockManager
        reloadableId: "veyra-session-lock"

        onLockedChanged: root.syncLockState(locked)

        WlSessionLockSurface {
            id: lockSurface

            function focusLockInput() {
                if (!lockManager.locked)
                    return;
                if (typeof lockSurface.requestActivate === "function")
                    lockSurface.requestActivate();
                authBox.forceFocus();
            }

            Connections {
                target: ipcController
                function onRefocusRequested() {
                    if (!lockManager.locked)
                        return;
                    wakeFocusRetry.attempts = 0;
                    lockSurface.focusLockInput();
                    wakeFocusRetry.restart();
                }
            }

            Timer {
                id: wakeFocusRetry

                property int attempts: 0

                interval: 300
                repeat: true
                running: false
                onTriggered: {
                    attempts += 1;
                    if (!lockManager.locked || attempts > 10) {
                        stop();
                        return;
                    }
                    lockSurface.focusLockInput();
                }
            }

            Rectangle {
                id: mainOverlay

                property bool ready: false

                focus: true
                Component.onCompleted: {
                    Qt.callLater(() => {
                        mainOverlay.ready = true;
                        lockSurface.focusLockInput();
                    });
                }
                anchors.fill: parent
                // Always keep the session-lock surface opaque, even if shell panels are translucent.
                color: Theme.opaqueBg
                opacity: 1
                state: ipcController.unlocking ? "unlocking" : (ready ? "locked" : "hidden")
                states: [
                    State {
                        name: "hidden"

                        PropertyChanges {
                            target: bgRect
                            opacity: 0
                        }

                        PropertyChanges {
                            target: dimOverlay
                            opacity: 1
                        }

                        PropertyChanges {
                            target: mainContent
                            opacity: 0
                        }

                        PropertyChanges {
                            target: mainContentTranslate
                            y: 20
                        }

                        PropertyChanges {
                            target: mainContentScale
                            xScale: 0.98
                            yScale: 0.98
                        }

                        PropertyChanges {
                            target: topLeftGroup
                            opacity: 0
                        }

                        PropertyChanges {
                            target: topLeftTranslate
                            y: -15
                        }

                        PropertyChanges {
                            target: topRightGroup
                            opacity: 0
                        }

                        PropertyChanges {
                            target: topRightTranslate
                            y: -15
                        }

                        PropertyChanges {
                            target: clockGroup
                            opacity: 0
                        }

                        PropertyChanges {
                            target: clockTranslate
                            y: -20
                        }

                        PropertyChanges {
                            target: authBox
                            opacity: 0
                        }

                        PropertyChanges {
                            target: authTranslate
                            y: 24
                        }

                    },
                    State {
                        name: "locked"

                        PropertyChanges {
                            target: bgRect
                            opacity: 1
                        }

                        PropertyChanges {
                            target: dimOverlay
                            opacity: 0
                        }

                        PropertyChanges {
                            target: mainContent
                            opacity: 1
                        }

                        PropertyChanges {
                            target: mainContentTranslate
                            y: 0
                        }

                        PropertyChanges {
                            target: mainContentScale
                            xScale: 1
                            yScale: 1
                        }

                        PropertyChanges {
                            target: topLeftGroup
                            opacity: 1
                        }

                        PropertyChanges {
                            target: topLeftTranslate
                            y: 0
                        }

                        PropertyChanges {
                            target: topRightGroup
                            opacity: 1
                        }

                        PropertyChanges {
                            target: topRightTranslate
                            y: 0
                        }

                        PropertyChanges {
                            target: clockGroup
                            opacity: 1
                        }

                        PropertyChanges {
                            target: clockTranslate
                            y: 0
                        }

                        PropertyChanges {
                            target: authBox
                            opacity: 1
                        }

                        PropertyChanges {
                            target: authTranslate
                            y: 0
                        }

                    },
                    State {
                        name: "unlocking"

                        PropertyChanges {
                            target: bgRect
                            opacity: 1
                        }

                        PropertyChanges {
                            target: dimOverlay
                            opacity: 0
                        }

                        PropertyChanges {
                            target: mainContent
                            opacity: 0
                        }

                        PropertyChanges {
                            target: mainContentTranslate
                            y: -40
                        }

                        PropertyChanges {
                            target: mainContentScale
                            xScale: 1.02
                            yScale: 1.02
                        }

                    }
                ]
                transitions: [
                    Transition {
                        to: "locked"

                        SequentialAnimation {
                            ParallelAnimation {
                                NumberAnimation {
                                    target: bgRect
                                    property: "opacity"
                                    duration: Constants.animExpressive
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: dimOverlay
                                    property: "opacity"
                                    duration: Constants.animNormal
                                    easing.type: Easing.OutExpo
                                }

                                NumberAnimation {
                                    target: mainContent
                                    property: "opacity"
                                    duration: Constants.animNormal
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: mainContentTranslate
                                    property: "y"
                                    duration: Constants.animExpressive
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    targets: [mainContentScale]
                                    properties: "xScale,yScale"
                                    duration: Constants.animExpressive
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: clockGroup
                                    property: "opacity"
                                    duration: Constants.animExpressive
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: clockTranslate
                                    property: "y"
                                    duration: Math.round(Constants.animExpressive * 1.1)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 1.08
                                }

                                NumberAnimation {
                                    target: authBox
                                    property: "opacity"
                                    duration: Constants.animSlow
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: authTranslate
                                    property: "y"
                                    duration: Math.round(Constants.animExpressive * 1.1)
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 1.15
                                }

                                NumberAnimation {
                                    targets: [topLeftGroup, topRightGroup]
                                    property: "opacity"
                                    duration: Constants.animNormal
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    targets: [topLeftTranslate, topRightTranslate]
                                    property: "y"
                                    duration: Constants.animSlow
                                    easing.type: Easing.OutBack
                                    easing.overshoot: 1.1
                                }

                            }

                            ScriptAction {
                                script: lockSurface.focusLockInput()
                            }

                        }

                    },
                    Transition {
                        to: "unlocking"

                        SequentialAnimation {
                            ParallelAnimation {
                                NumberAnimation {
                                    target: mainContent
                                    property: "opacity"
                                    duration: Math.round(Constants.animNormal * 0.9)
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    target: mainContentTranslate
                                    property: "y"
                                    duration: Constants.animNormal
                                    easing.type: Easing.OutCubic
                                }

                                NumberAnimation {
                                    targets: [mainContentScale]
                                    properties: "xScale,yScale"
                                    duration: Constants.animNormal
                                    easing.type: Easing.OutCubic
                                }

                            }

                            ScriptAction {
                                script: root.unlockSession()
                            }

                        }

                    }
                ]

                Background {
                    id: bgRect

                    anchors.fill: parent
                }

                Rectangle {
                    id: dimOverlay

                    anchors.fill: parent
                    color: Theme.opaqueBg
                    opacity: 0
                }

                Item {
                    id: mainContent

                    anchors.fill: parent
                    transform: [
                        Translate {
                            id: mainContentTranslate
                        },
                        Scale {
                            id: mainContentScale

                            origin.x: mainContent.width / 2
                            origin.y: mainContent.height / 2
                        }
                    ]

                    TopLeftGroup {
                        id: topLeftGroup

                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: Constants.size2Xl

                        transform: Translate {
                            id: topLeftTranslate
                        }

                    }

                    TopRightGroup {
                        id: topRightGroup

                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Constants.size2Xl

                        transform: Translate {
                            id: topRightTranslate
                        }

                    }

                    ColumnLayout {
                        id: centerGroup

                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -Constants.sizeLg
                        spacing: Constants.size2Xl
                        width: Math.min(parent.width - 48, 480)

                        ClockGroup {
                            id: clockGroup

                            Layout.alignment: Qt.AlignHCenter

                            transform: Translate {
                                id: clockTranslate
                            }

                        }

                        AuthBox {
                            id: authBox

                            focus: true
                            Layout.alignment: Qt.AlignHCenter
                            backgroundItem: bgRect
                            typedPassword: root.typedPassword
                            authFailed: ipcController.authFailed
                            authenticating: ipcController.authenticating
                            locked: lockManager.locked
                            onPasswordChanged: (text) => {
                                root.typedPassword = text;
                                if (text.length > 0)
                                    ipcController.authFailed = false;

                            }
                            onSubmitPassword: (pwd) => {
                                ipcController.submitPassword(pwd);
                            }
                            onClearRequested: () => {
                                root.typedPassword = "";
                                ipcController.authFailed = false;
                            }

                            transform: Translate {
                                id: authTranslate
                            }

                        }

                    }

                    HoverHandler {
                        onPointChanged: {
                            if (lockManager.locked && !authBox.hasInputFocus)
                                lockSurface.focusLockInput();
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        z: -1
                        onClicked: {
                            if (authBox.hasInputFocus && root.typedPassword.length > 0) {
                                root.typedPassword = "";
                                ipcController.authFailed = false;
                            }
                            lockSurface.focusLockInput();
                        }
                    }

                }

            }

        }

    }

}
