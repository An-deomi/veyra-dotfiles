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
    property double lockedAtMs: 0
    property bool graceAllowed: false
    property bool _pendingStrictLock: false

    function isGraceActive() {
        if (!lockManager.locked || !root.graceAllowed)
            return false;
        const graceMs = Math.max(0, Number(SettingsService.lockScreenGraceSeconds || 0)) * 1000;
        if (graceMs <= 0)
            return false;
        if ((Date.now() - root.lockedAtMs) <= graceMs)
            return true;
        root.revokeGrace();
        return false;
    }

    function revokeGrace() {
        root.graceAllowed = false;
        graceExpiryTimer.stop();
    }

    function tryGraceUnlock() {
        if (!root.isGraceActive())
            return false;
        root.revokeGrace();
        root.unlockSession();
        return true;
    }

    function requestLock(strictMode) {
        LockScreenWidgetRegistry.closeEditor();
        if (strictMode)
            root.revokeGrace();
        if (!lockManager.locked) {
            root._pendingStrictLock = Boolean(strictMode);
            AppState.closeAllWidgets();
            AppState.screenLocked = true;
            ipcController.reset();
            lockManager.locked = true;
            if (!lockManager.locked) {
                root._pendingStrictLock = false;
                AppState.screenLocked = false;
            } else {
                root.syncLockState(true);
            }
        } else {
            ipcController.refocusRequested();
        }
    }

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
            root.lockedAtMs = Date.now();
            const graceSec = Math.max(0, Number(SettingsService.lockScreenGraceSeconds || 0));
            const allowGrace = !root._pendingStrictLock && graceSec > 0;
            root._pendingStrictLock = false;
            root.graceAllowed = allowGrace;
            if (allowGrace) {
                graceExpiryTimer.interval = graceSec * 1000;
                graceExpiryTimer.restart();
            } else {
                graceExpiryTimer.stop();
            }
            if (DisplayProfileService.gameModeActive) {
                root.pausedDirectScanout = true;
                root.setDirectScanout(false);
            }
        } else {
            root.revokeGrace();
            root.lockedAtMs = 0;
            root._pendingStrictLock = false;
            if (root.pausedDirectScanout) {
                root.pausedDirectScanout = false;
                if (DisplayProfileService.gameModeActive)
                    root.setDirectScanout(true);
            }
        }
    }

    Timer {
        id: graceExpiryTimer

        repeat: false
        onTriggered: root.graceAllowed = false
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

        onLockRequested: root.requestLock(false)
        onStrictLockRequested: root.requestLock(true)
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
                    Keys.onPressed: (event) => {
                        if (root.tryGraceUnlock())
                            event.accepted = true;
                    }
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

                    // User-placed Veyra plugin widgets on the lock screen (zero idle CPU when unlocked)
                    LockScreenWidgetCanvas {
                        id: lockWidgetCanvas

                        anchors.fill: parent
                        visible: SettingsService.lockScreenShowWidgets
                        screenName: (lockSurface.screen && lockSurface.screen.name)
                            ? String(lockSurface.screen.name)
                            : LockScreenWidgetRegistry.defaultScreenName()
                        editorMode: false
                        activeSurface: lockManager.locked
                        // Pause widget canvas repaints while typing/unlocking so input stays 60 FPS crisp
                        pauseAnimations: root.typedPassword.length > 0 || ipcController.authenticating || ipcController.unlocking
                        z: 1
                    }

                    TopLeftGroup {
                        id: topLeftGroup

                        visible: SettingsService.lockScreenShowCornerStatus
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.margins: Constants.size2Xl
                        z: 5

                        transform: Translate {
                            id: topLeftTranslate
                        }

                    }

                    TopRightGroup {
                        id: topRightGroup

                        visible: SettingsService.lockScreenShowCornerStatus
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: Constants.size2Xl
                        z: 5

                        transform: Translate {
                            id: topRightTranslate
                        }

                    }

                    // Positioned ClockGroup (uses default centered stack unless customized in Lock Editor)
                    ClockGroup {
                        id: clockGroup

                        readonly property bool hasCustomPos: SettingsService.lockScreenClockX >= 0 && SettingsService.lockScreenClockY >= 0
                        readonly property real defaultX: Math.round((mainContent.width - width) / 2)
                        readonly property real defaultY: Math.round((mainContent.height - height - authBox.height - (height > 0 ? Constants.size2Xl : 0)) / 2 - Constants.sizeLg)

                        x: hasCustomPos
                            ? Math.max(0, Math.min(Math.max(0, mainContent.width - width), Math.round(SettingsService.lockScreenClockX * mainContent.width - width / 2)))
                            : defaultX
                        y: hasCustomPos
                            ? Math.max(0, Math.min(Math.max(0, mainContent.height - height), Math.round(SettingsService.lockScreenClockY * mainContent.height - height / 2)))
                            : defaultY
                        z: 10

                        transform: Translate {
                            id: clockTranslate
                        }

                    }

                    // Positioned AuthBox (uses default centered stack unless customized in Lock Editor)
                    AuthBox {
                        id: authBox

                        readonly property bool hasCustomPos: SettingsService.lockScreenAuthX >= 0 && SettingsService.lockScreenAuthY >= 0
                        readonly property real defaultX: Math.round((mainContent.width - width) / 2)
                        readonly property real defaultY: clockGroup.height > 0
                            ? Math.round(clockGroup.defaultY + clockGroup.height + Constants.size2Xl)
                            : Math.round((mainContent.height - height) / 2 - Constants.sizeLg)

                        focus: true
                        x: hasCustomPos
                            ? Math.max(0, Math.min(Math.max(0, mainContent.width - width), Math.round(SettingsService.lockScreenAuthX * mainContent.width - width / 2)))
                            : defaultX
                        y: hasCustomPos
                            ? Math.max(0, Math.min(Math.max(0, mainContent.height - height), Math.round(SettingsService.lockScreenAuthY * mainContent.height - height / 2)))
                            : defaultY
                        z: 12
                        backgroundItem: bgRect
                        typedPassword: root.typedPassword
                        authFailed: ipcController.authFailed
                        authenticating: ipcController.authenticating
                        locked: lockManager.locked
                        graceActive: root.graceAllowed && SettingsService.lockScreenGraceSeconds > 0
                        onGraceActivity: root.tryGraceUnlock()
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

                    LockPowerBar {
                        id: lockPowerBar

                        visible: SettingsService.lockScreenShowPowerButtons
                        anchors.bottom: parent.bottom
                        anchors.right: parent.right
                        anchors.margins: Constants.size2Xl
                        z: 10
                        onActionAboutToRun: () => root.revokeGrace()
                    }

                    HoverHandler {
                        id: lockHoverHandler

                        property bool hasInitPoint: false
                        property real initX: 0
                        property real initY: 0

                        onPointChanged: {
                            if (lockManager.locked && root.graceAllowed && SettingsService.lockScreenGraceSeconds > 0) {
                                const px = point.position.x;
                                const py = point.position.y;
                                if (!hasInitPoint) {
                                    hasInitPoint = true;
                                    initX = px;
                                    initY = py;
                                } else {
                                    const dx = px - initX;
                                    const dy = py - initY;
                                    if ((dx * dx + dy * dy) > 25 && root.tryGraceUnlock())
                                        return;
                                }
                            }
                            if (lockManager.locked && !authBox.hasInputFocus)
                                lockSurface.focusLockInput();
                        }
                    }

                    Connections {
                        target: lockManager
                        function onLockedChanged() {
                            lockHoverHandler.hasInitPoint = false;
                            lockPowerBar.resetArmed();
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

    // Lazy-loaded full-screen unlocked Lock Screen Editor (zero overhead when closed)
    LazyLoader {
        id: lockEditorLoader

        active: LockScreenWidgetRegistry.editorOpen && !lockManager.locked
        component: Component {
            LockScreenEditorWindow {}
        }
    }

}
