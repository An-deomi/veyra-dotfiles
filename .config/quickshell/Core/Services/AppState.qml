import QtQuick
import Quickshell
import qs.Core
import qs.Core.Services
pragma Singleton

Item {
    id: appState

    property string activeWidget: ""
    property var activeWidgetsList: []
    readonly property bool isFocusWidgetOpen: isWidgetOpen("launcher") || isWidgetOpen("clipboard") || isWidgetOpen("wallpaper") || isWidgetOpen("emoji") || isWidgetOpen("powerMenu") || isWidgetOpen("screenshot")
    property int pendingSettingsTab: -1
    // Set by the settings search; the matching page jumps to and highlights it.
    property string pendingSettingLabel: ""
    property string pendingSettingGroup: ""
    property string pendingSettingSubTab: ""
    property string pendingBarWidgetId: ""
    property string pendingBarWidgetLane: ""
    property var launcherApps: []
    property var emojiList: []
    property var availableFonts: []
    property bool socketsCleaned: true
    property real islandWidth: 180
    property real islandHeight: Constants.size3Xl
    property bool isIslandOpen: false
    property bool isConvexOpen: false
    property real barConvexWidth: 220
    property real barConvexHeight: Constants.size4Xl
    property var activeTrayItem: null
    property bool hasActiveNotification: false
    property bool textInputActive: false
    // Keep popup dismissal from cancelling a Polkit route-change request.
    property bool polkitAuthActive: false
    // True while WlSessionLock holds the Wayland session lock; pauses hot-reload and restart IPC.
    property bool screenLocked: false
    property real activeNotificationWidth: 0
    property real activeNotificationHeight: 0
    // Runtime personalization & companion state (non-persisted)
    property string lastArenaGame: ""
    property int lastArenaDurationSec: 0
    property double lastArenaExitMs: 0
    property var weatherSnapshot: null
    property int pomoModeMinutes: 25
    property bool pomoRunning: false
    property int pomoRemainingSec: 25 * 60
    property bool pomoGgVisible: false
    property var gameLibrary: []
    property var vibeList: []

    function selectPomoMode(mins) {
        const m = Math.max(1, Math.round(Number(mins) || 25));
        pomoRunning = false;
        pomoGgVisible = false;
        pomoGgTimer.stop();
        pomoModeMinutes = m;
        pomoRemainingSec = m * 60;
    }

    function togglePomo() {
        if (pomoRemainingSec <= 0)
            pomoRemainingSec = pomoModeMinutes * 60;
        pomoGgVisible = false;
        pomoRunning = !pomoRunning;
    }

    function resetPomo() {
        selectPomoMode(pomoModeMinutes);
    }

    Timer {
        id: pomoTimer

        interval: 1000
        repeat: true
        running: appState.pomoRunning
        onTriggered: {
            if (appState.pomoRemainingSec > 1) {
                appState.pomoRemainingSec -= 1;
            } else {
                appState.pomoRemainingSec = 0;
                appState.pomoRunning = false;
                appState.pomoGgVisible = true;
                pomoGgTimer.restart();
                SettingsService.playUiSound("timer-done");
                IslandEventService.showEvent("pomodoro", "Focus Timer", appState.pomoModeMinutes + "m complete!", "clock", 100, 3200);
            }
        }
    }

    Timer {
        id: pomoGgTimer

        interval: 4500
        repeat: false
        onTriggered: appState.pomoGgVisible = false
    }
    readonly property var focusWidgets: ["launcher", "clipboard", "wallpaper", "emoji", "screenshot", "powerMenu"]
    readonly property var standaloneWindows: ["veyra_settings", "veyra_keybinds"]

    signal toggleWidget(string widgetId)
    signal openWidget(string widgetId)

    function isBarWidget(id) {
        if (!id)
            return false;

        return id === "islandOverview" || id === "quicknote" || id === "controlCenter" || id === "notificationsCenter" || id === "music" || id === "sysmon" || id === "clock" || id.startsWith("systemTray_");
    }

    function isFocusWidget(id) {
        return focusWidgets.indexOf(id) !== -1;
    }

    function isBarOverlayWidget(id) {
        return isFocusWidget(id) || isBarWidget(id);
    }

    function isStandaloneWindow(id) {
        return standaloneWindows.indexOf(id) !== -1;
    }

    function isWidgetOpen(id) {
        if (!id || isStandaloneWindow(id))
            return false;

        if (activeWidget === id)
            return true;

        return activeWidgetsList.indexOf(id) !== -1;
    }

    function getSlot(widgetId, barStyle) {
        if (isFocusWidget(widgetId))
            return "focus";

        let s = barStyle || SettingsService.barStyle;
        if (s === "island")
            return "center";

        // convex
        if (widgetId === "quicknote")
            return "left";

        // music, sysmon, and islandOverview share the convex center panel (ConvexCenterPanel);
        // opening one must close the other, so they belong to the same slot
        if (widgetId === "music" || widgetId === "sysmon" || widgetId === "islandOverview")
            return "center";

        if (widgetId === "controlCenter" || widgetId === "notificationsCenter" || widgetId === "clock" || widgetId.startsWith("systemTray_"))
            return "right";

        return widgetId;
    }

    function closeWidget(widgetId) {
        if (!widgetId)
            return ;

        if (widgetId.startsWith("systemTray_") || activeWidget === widgetId)
            activeTrayItem = null;

        let idx = activeWidgetsList.indexOf(widgetId);
        if (idx !== -1) {
            let next = activeWidgetsList.slice();
            next.splice(idx, 1);
            activeWidgetsList = next;
        }
        if (activeWidget === widgetId)
            activeWidget = "";

    }

    function closeAllWidgets() {
        activeTrayItem = null;
        activeWidgetsList = [];
        activeWidget = "";
    }

    function openWidgetInternal(widgetId) {
        if (!widgetId || isStandaloneWindow(widgetId))
            return ;

        let slot = getSlot(widgetId);
        // Rule 1: Focus widgets close each other, but do NOT close bar widgets
        if (slot === "focus") {
            let next = [];
            for (let i = 0; i < activeWidgetsList.length; i++) {
                let item = activeWidgetsList[i];
                if (isFocusWidget(item))
                    continue;

                next.push(item);
            }
            next.push(widgetId);
            activeWidgetsList = next;
            activeWidget = widgetId;
            return ;
        }
        // Rule 2: Opening a bar widget closes widgets in the same slot, but keeps focus widgets open
        let next = [];
        for (let i = 0; i < activeWidgetsList.length; i++) {
            let item = activeWidgetsList[i];
            if (getSlot(item) === slot)
                continue;

            next.push(item);
        }
        if (next.indexOf(widgetId) === -1)
            next.push(widgetId);

        activeWidgetsList = next;
        activeWidget = widgetId;
    }

    function toggleWidgetInternal(widgetId) {
        if (!widgetId) {
            closeAllWidgets();
            return ;
        }
        if (isStandaloneWindow(widgetId))
            return ;

        if (isWidgetOpen(widgetId))
            closeWidget(widgetId);
        else
            openWidgetInternal(widgetId);
    }

    onActiveWidgetChanged: {
        if (activeWidget === "") {
            let next = [];
            for (let i = 0; i < activeWidgetsList.length; i++) {
                let item = activeWidgetsList[i];
                if (isFocusWidget(item))
                    next.push(item);

            }
            if (next.length !== activeWidgetsList.length)
                activeWidgetsList = next;

        } else {
            if (activeWidgetsList.indexOf(activeWidget) === -1)
                openWidgetInternal(activeWidget);

        }
    }
    onToggleWidget: (widgetId) => {
        toggleWidgetInternal(widgetId);
    }
    onOpenWidget: (widgetId) => {
        openWidgetInternal(widgetId);
    }
}
