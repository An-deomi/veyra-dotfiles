import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Per-monitor bottom-layer host for user desktop widget plugins.
// Mounted inside a LazyLoader in shell.qml so it incurs zero idle cost when
// no desktop widgets are active.
Scope {
    id: root

    property bool gamingWorkspaceHidden: false
    property int systemConsumerCount: 0
    property string _cpuTempPath: ""
    property bool _cpuTempProbed: false
    property real _prevCpuTotal: 0
    property real _prevCpuIdle: 0
    property bool _netSubscribed: false

    readonly property bool systemSamplingActive: root.systemConsumerCount > 0 && !sharedEcoApi.desktopCovered

    function _syncNetSub() {
        const want = root.systemSamplingActive;
        if (want === root._netSubscribed)
            return;
        root._netSubscribed = want;
        if (want)
            NetSpeedService.addConsumer();
        else
            NetSpeedService.removeConsumer();
    }

    Component.onCompleted: root._syncNetSub()
    Component.onDestruction: {
        if (root._netSubscribed) {
            root._netSubscribed = false;
            NetSpeedService.removeConsumer();
        }
    }

    function setSystemSubscribed(want) {
        if (want)
            root.systemConsumerCount += 1;
        else
            root.systemConsumerCount = Math.max(0, root.systemConsumerCount - 1);
    }

    function parseCpuStat(rawText) {
        const lines = String(rawText || "").split(/\r?\n/);
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i].trim();
            if (!line.startsWith("cpu "))
                continue;
            const parts = line.split(/\s+/);
            if (parts.length < 5)
                return;
            let total = 0;
            for (let j = 1; j < parts.length; j++) {
                const v = Number(parts[j]);
                if (Number.isFinite(v))
                    total += v;
            }
            const idle = (Number(parts[4]) || 0) + (Number(parts[5]) || 0);
            if (root._prevCpuTotal > 0 && total > root._prevCpuTotal) {
                const dTotal = total - root._prevCpuTotal;
                const dIdle = Math.max(0, idle - root._prevCpuIdle);
                const pct = Math.round(Math.max(0, Math.min(100, (1 - (dIdle / dTotal)) * 100)));
                sharedSystemApi.cpuPercent = pct;
                const nextHist = sharedSystemApi.history.slice();
                nextHist.push(pct);
                if (nextHist.length > 24)
                    nextHist.splice(0, nextHist.length - 24);
                sharedSystemApi.history = nextHist;
            }
            root._prevCpuTotal = total;
            root._prevCpuIdle = idle;
            return;
        }
    }

    function parseMemInfo(rawText) {
        const lines = String(rawText || "").split(/\r?\n/);
        let memTotalKb = 0;
        let memAvailKb = -1;
        let memFreeKb = 0;
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.startsWith("MemTotal:"))
                memTotalKb = Number(line.replace(/[^0-9]/g, "")) || 0;
            else if (line.startsWith("MemAvailable:"))
                memAvailKb = Number(line.replace(/[^0-9]/g, ""));
            else if (line.startsWith("MemFree:"))
                memFreeKb = Number(line.replace(/[^0-9]/g, "")) || 0;
        }
        if (memTotalKb <= 0)
            return;
        const avail = memAvailKb >= 0 ? memAvailKb : memFreeKb;
        const usedKb = Math.max(0, memTotalKb - avail);
        const totalGb = memTotalKb / (1024 * 1024);
        const usedGb = usedKb / (1024 * 1024);
        sharedSystemApi.memTotalGb = Math.round(totalGb * 10) / 10;
        sharedSystemApi.memUsedGb = Math.round(usedGb * 10) / 10;
        sharedSystemApi.memPercent = Math.round(Math.max(0, Math.min(100, (usedKb / memTotalKb) * 100)));
    }

    function parseCpuTemp(rawText) {
        const raw = Number(String(rawText || "").trim());
        if (!Number.isFinite(raw) || raw <= 0) {
            sharedSystemApi.cpuTempC = -1;
            return;
        }
        const deg = raw >= 1000 ? Math.round(raw / 1000) : Math.round(raw);
        sharedSystemApi.cpuTempC = (deg >= 0 && deg <= 150) ? deg : -1;
    }

    onSystemSamplingActiveChanged: {
        root._syncNetSub();
        if (root.systemSamplingActive && !root._cpuTempProbed) {
            root._cpuTempProbed = true;
            cpuTempProbeProc.running = true;
        }
    }

    // Shared reactive media facade backed directly by Veyra's MprisService.
    // Prevents plugins from spawning duplicate playerctl processes.
    QtObject {
        id: sharedMediaApi

        readonly property var activePlayer: MprisService.activePlayer
        readonly property bool hasPlayer: MprisService.activePlayer !== null
        readonly property bool isPlaying: MprisService.isPlaying
        readonly property string playerName: MprisService.activePlayerName
        readonly property string trackTitle: activePlayer ? String(activePlayer.trackTitle || "") : ""
        readonly property string trackArtist: activePlayer ? String(activePlayer.trackArtist || "") : ""
        readonly property string trackAlbum: activePlayer ? String(activePlayer.trackAlbum || "") : ""
        readonly property string trackArtUrl: activePlayer ? String(activePlayer.trackArtUrl || "") : ""
        readonly property real position: activePlayer ? Number(activePlayer.position || 0) : 0
        readonly property real length: activePlayer ? Number(activePlayer.length || 0) : 0
        readonly property real progress: (length > 0 && Number.isFinite(position))
            ? Math.max(0, Math.min(1, position / length))
            : 0
        readonly property bool canControl: Boolean(activePlayer && activePlayer.canControl)
        readonly property bool canGoPrevious: Boolean(activePlayer && activePlayer.canGoPrevious)
        readonly property bool canGoNext: Boolean(activePlayer && activePlayer.canGoNext)
        readonly property bool canTogglePlaying: Boolean(activePlayer && activePlayer.canTogglePlaying)
        readonly property bool canSeek: Boolean(activePlayer && activePlayer.canSeek && length > 0)

        function togglePlaying() {
            if (activePlayer)
                activePlayer.togglePlaying();
        }

        function next() {
            if (activePlayer)
                activePlayer.next();
        }

        function previous() {
            if (activePlayer)
                activePlayer.previous();
        }

        function seek(seconds) {
            if (!activePlayer || !canSeek)
                return;
            const target = Math.max(0, Math.min(length, Number(seconds)));
            if (Number.isFinite(target))
                activePlayer.position = target;
        }

        function formatTime(seconds) {
            return MprisService.formatTime(seconds);
        }
    }

    // Shared Eco Visuals facade backed by SystemInfoService, SettingsService, and HyprlandService.
    QtObject {
        id: sharedEcoApi

        readonly property bool active: SystemInfoService.ecoVisualsActive
        readonly property string level: SettingsService.autoBatteryEcoLevel || "balanced"
        readonly property bool isMax: SystemInfoService.ecoVisualsActive && level === "max"
        readonly property string powerProfile: SystemInfoService.effectivePowerProfile
        readonly property bool powerSaver: powerProfile === "power-saver"
        readonly property bool animationsEnabled: HyprlandService.enableAnimations && !isMax
        readonly property bool screenLocked: AppState.screenLocked
        readonly property bool desktopCovered: AppState.screenLocked
            || LockScreenWidgetRegistry.editorOpen
            || HyprlandService.isTrueFullscreen
            || (SettingsService.pauseDesktopWhenCovered && HyprlandService.desktopOccluded)
            || DisplayProfileService.gameModeActive
            || root.gamingWorkspaceHidden
    }

    // Shared Cava audio spectrum facade backed by Veyra's single CavaService process.
    QtObject {
        id: sharedAudioApi

        readonly property var bars: CavaService.cavaData
        readonly property bool active: CavaService.isCavaActive
        readonly property bool hasSignal: CavaService.hasAudioSignal
        readonly property bool isPlaying: MprisService.isPlaying
        readonly property bool anyAudio: SettingsService.desktopCavaAnyAudio
    }

    // Zero-daemon ref-counted system metrics facade reading /proc and one probed
    // hwmon/thermal sensor file only while at least one visible widget subscribes.
    QtObject {
        id: sharedSystemApi

        property int cpuPercent: 0
        property real memUsedGb: 0
        property real memTotalGb: 0
        property int memPercent: 0
        property int cpuTempC: -1
        property var history: []
        readonly property int batteryPercent: SystemInfoService.batteryLevel
        readonly property bool hasBattery: SystemInfoService.hasBattery
        readonly property string batteryStatus: SystemInfoService.batteryStatus
        readonly property string powerProfile: SystemInfoService.effectivePowerProfile
        readonly property real downloadBps: NetSpeedService.downloadBps
        readonly property real uploadBps: NetSpeedService.uploadBps
        readonly property bool active: root.systemSamplingActive
    }

    Process {
        id: cpuTempProbeProc

        command: [
            "sh", "-c",
            "for d in /sys/class/hwmon/hwmon*; do "
            + "n=$(cat \"$d/name\" 2>/dev/null); "
            + "case \"$n\" in coretemp|k10temp|zenpower) [ -r \"$d/temp1_input\" ] && echo \"$d/temp1_input\" && exit 0 ;; esac; "
            + "done; "
            + "for z in /sys/class/thermal/thermal_zone*; do "
            + "t=$(cat \"$z/type\" 2>/dev/null); "
            + "case \"$t\" in x86_pkg_temp|cpu-thermal|Tctl|acpitz) [ -r \"$z/temp\" ] && echo \"$z/temp\" && exit 0 ;; esac; "
            + "done"
        ]
        stdout: StdioCollector {
            id: cpuTempProbeOut
            onStreamFinished: {
                const candidate = String(cpuTempProbeOut.text || "").trim().split(/\r?\n/)[0] || "";
                if (candidate !== "") {
                    root._cpuTempPath = candidate;
                    cpuTempView.reload();
                }
            }
        }
    }

    FileView {
        id: cpuStatView

        path: "/proc/stat"
        watchChanges: false
        printErrors: false
        onLoaded: root.parseCpuStat(text())
    }

    FileView {
        id: memInfoView

        path: "/proc/meminfo"
        watchChanges: false
        printErrors: false
        onLoaded: root.parseMemInfo(text())
    }

    FileView {
        id: cpuTempView

        path: root._cpuTempPath
        watchChanges: false
        printErrors: false
        onLoaded: root.parseCpuTemp(text())
    }

    Timer {
        id: systemSampleTimer

        interval: sharedEcoApi.isMax ? 4000 : 2000
        repeat: true
        running: root.systemSamplingActive
        triggeredOnStart: true
        onTriggered: {
            cpuStatView.reload();
            memInfoView.reload();
            if (root._cpuTempPath !== "")
                cpuTempView.reload();
        }
    }

    // Shared reactive todo.json facade synced live with Clock/Dashboard planner.
    // Uses FileView watchChanges for live updates and one-shot todo.py save on toggle.
    FileView {
        id: sharedTodoFile

        path: XdgPaths.dataDir + "/todo.json"
        watchChanges: true
        printErrors: false
        onLoaded: sharedTodosApi.applyRawJson(text())
        onLoadFailed: sharedTodosApi.applyEmpty()
        onFileChanged: reload()
    }

    Process {
        id: sharedTodoSaveProc

        stdinEnabled: true
        onExited: {
            if (sharedTodosApi.savePending) {
                sharedTodosApi.savePending = false;
                sharedTodosApi.persistItems();
            }
        }
    }

    QtObject {
        id: sharedTodosApi

        property var items: []
        property int revision: 0
        property bool loaded: false
        property bool savePending: false

        readonly property int totalCount: items.length
        readonly property int doneCount: {
            const _rev = revision;
            let c = 0;
            for (let i = 0; i < items.length; i++) {
                if (items[i] && items[i].done)
                    c += 1;
            }
            return c + (_rev * 0);
        }
        readonly property int openCount: Math.max(0, totalCount - doneCount)

        function sanitizeList(raw) {
            const out = [];
            if (!Array.isArray(raw))
                return out;
            for (let i = 0; i < raw.length; i++) {
                const t = raw[i];
                if (!t || typeof t !== "object")
                    continue;
                const text = String(t.text || "").trim();
                if (text === "")
                    continue;
                const rawDue = String(t.dueDate || "").trim();
                const due = /^\d{4}-\d{2}-\d{2}$/.test(rawDue) ? rawDue : "";
                const rawPrio = String(t.priority || "normal").toLowerCase();
                const prio = (rawPrio === "high" || rawPrio === "low") ? rawPrio : "normal";
                out.push({
                    "text": text,
                    "done": Boolean(t.done),
                    "dueDate": due,
                    "priority": prio
                });
            }
            return out;
        }

        function applyRawJson(rawText) {
            const trimmed = String(rawText || "").trim();
            if (trimmed === "") {
                applyEmpty();
                return;
            }
            try {
                const parsed = JSON.parse(trimmed);
                items = sanitizeList(parsed);
            } catch (err) {
                console.warn("Veyra DesktopWidgetsLayer: could not parse todo.json:", err);
                items = [];
            }
            loaded = true;
            revision += 1;
        }

        function applyEmpty() {
            items = [];
            loaded = true;
            revision += 1;
        }

        function reload() {
            sharedTodoFile.reload();
        }

        function persistItems() {
            if (XdgPaths.safeTestMode)
                return;
            if (sharedTodoSaveProc.running) {
                savePending = true;
                return;
            }
            sharedTodoSaveProc.stdinEnabled = true;
            sharedTodoSaveProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/todo.py",
                "save"
            ];
            sharedTodoSaveProc.running = true;
            sharedTodoSaveProc.write(JSON.stringify(items));
            sharedTodoSaveProc.stdinEnabled = false;
        }

        function toggle(index) {
            const idx = Number(index);
            if (!Number.isInteger(idx) || idx < 0 || idx >= items.length)
                return false;
            const next = items.slice();
            const old = next[idx];
            next[idx] = {
                "text": String(old.text || ""),
                "done": !Boolean(old.done),
                "dueDate": String(old.dueDate || ""),
                "priority": String(old.priority || "normal")
            };
            items = next;
            revision += 1;
            persistItems();
            return true;
        }
    }

    Variants {
        model: Quickshell.screens

        delegate: Scope {
            id: screenScope

            required property var modelData
            readonly property string screenName: modelData && modelData.name ? String(modelData.name) : "default"
            readonly property var screenWidgets: {
                const _rev = DesktopWidgetRegistry.revision;
                return DesktopWidgetRegistry.widgetsForScreen(screenScope.screenName).slice();
            }

            LazyLoader {
                id: screenWinLoader

                active: screenScope.screenWidgets.length > 0 || DesktopWidgetRegistry.editMode

                component: Component {
                    PanelWindow {
                        id: screenWin

                        readonly property string screenName: screenScope.screenName
                        readonly property var screenWidgets: screenScope.screenWidgets

            property var widgetRegionList: []
            property bool menuOpen: false
            property int menuWidgetIndex: -1
            property real menuX: 0
            property real menuY: 0
            property bool snapEnabled: true
            property var activeGuidesV: []
            property var activeGuidesH: []

            function clearGuides() {
                if (activeGuidesV.length > 0)
                    activeGuidesV = [];
                if (activeGuidesH.length > 0)
                    activeGuidesH = [];
            }

            function computeSnap(dragUid, rawX, rawY, w, h, skipSnap) {
                const x = Math.round(Number(rawX) || 0);
                const y = Math.round(Number(rawY) || 0);
                if (skipSnap || !snapEnabled) {
                    clearGuides();
                    return { "x": x, "y": y };
                }

                const threshold = 10;
                const gridSize = 16;
                const xTargets = [screenWin.width / 2];
                const yTargets = [screenWin.height / 2];

                for (let i = 0; i < widgetRepeater.count; i++) {
                    const sib = widgetRepeater.itemAt(i);
                    if (!sib || !sib.instanceData || sib.instanceData.uid === dragUid)
                        continue;
                    xTargets.push(sib.x, sib.x + sib.width / 2, sib.x + sib.width);
                    yTargets.push(sib.y, sib.y + sib.height / 2, sib.y + sib.height);
                }

                const xOffsets = [0, w / 2, w];
                const yOffsets = [0, h / 2, h];

                let bestDx = threshold + 1;
                let snappedX = x;
                let matchedX = false;
                for (let oi = 0; oi < xOffsets.length; oi++) {
                    const edge = rawX + xOffsets[oi];
                    for (let ti = 0; ti < xTargets.length; ti++) {
                        const d = Math.abs(edge - xTargets[ti]);
                        if (d <= threshold && d < bestDx) {
                            bestDx = d;
                            snappedX = Math.round(xTargets[ti] - xOffsets[oi]);
                            matchedX = true;
                        }
                    }
                }

                let bestDy = threshold + 1;
                let snappedY = y;
                let matchedY = false;
                for (let oi = 0; oi < yOffsets.length; oi++) {
                    const edge = rawY + yOffsets[oi];
                    for (let ti = 0; ti < yTargets.length; ti++) {
                        const d = Math.abs(edge - yTargets[ti]);
                        if (d <= threshold && d < bestDy) {
                            bestDy = d;
                            snappedY = Math.round(yTargets[ti] - yOffsets[oi]);
                            matchedY = true;
                        }
                    }
                }

                const vGuides = [];
                if (matchedX) {
                    for (let oi = 0; oi < xOffsets.length; oi++) {
                        const edge = snappedX + xOffsets[oi];
                        for (let ti = 0; ti < xTargets.length; ti++) {
                            if (Math.abs(edge - xTargets[ti]) <= 1) {
                                const gx = Math.round(xTargets[ti]);
                                if (vGuides.indexOf(gx) === -1)
                                    vGuides.push(gx);
                            }
                        }
                    }
                } else {
                    snappedX = Math.round(x / gridSize) * gridSize;
                }

                const hGuides = [];
                if (matchedY) {
                    for (let oi = 0; oi < yOffsets.length; oi++) {
                        const edge = snappedY + yOffsets[oi];
                        for (let ti = 0; ti < yTargets.length; ti++) {
                            if (Math.abs(edge - yTargets[ti]) <= 1) {
                                const gy = Math.round(yTargets[ti]);
                                if (hGuides.indexOf(gy) === -1)
                                    hGuides.push(gy);
                            }
                        }
                    }
                } else {
                    snappedY = Math.round(y / gridSize) * gridSize;
                }

                activeGuidesV = vGuides;
                activeGuidesH = hGuides;
                return { "x": snappedX, "y": snappedY };
            }

            readonly property real menuWidgetOpacity: {
                const list = screenWin.screenWidgets || [];
                const inst = (screenWin.menuWidgetIndex >= 0 && screenWin.menuWidgetIndex < list.length)
                    ? list[screenWin.menuWidgetIndex]
                    : null;
                return (inst && inst.opacity !== undefined)
                    ? DesktopWidgetRegistry.clampOpacity(inst.opacity)
                    : 1.0;
            }

            function instanceByUid(uid, _rev) {
                void _rev;
                const list = screenWin.screenWidgets || [];
                for (let i = 0; i < list.length; i++) {
                    if (list[i] && list[i].uid === uid)
                        return list[i];
                }
                return null;
            }

            function syncWidgetModel() {
                const list = screenWin.screenWidgets || [];
                const indexByUid = ({});
                for (let i = 0; i < list.length; i++) {
                    const item = list[i];
                    if (item && typeof item.uid === "string" && item.uid !== "")
                        indexByUid[item.uid] = i;
                }
                for (let m = widgetListModel.count - 1; m >= 0; m--) {
                    const row = widgetListModel.get(m);
                    if (indexByUid[row.uid] === undefined)
                        widgetListModel.remove(m, 1);
                }
                const present = ({});
                for (let m = 0; m < widgetListModel.count; m++) {
                    const row = widgetListModel.get(m);
                    const uid = String(row.uid);
                    present[uid] = true;
                    const targetIdx = indexByUid[uid];
                    if (row.registryIndex !== targetIdx)
                        widgetListModel.setProperty(m, "registryIndex", targetIdx);
                }
                for (let i = 0; i < list.length; i++) {
                    const item = list[i];
                    if (!item || typeof item.uid !== "string" || item.uid === "")
                        continue;
                    if (!present[item.uid]) {
                        widgetListModel.append({ "uid": item.uid, "registryIndex": i });
                        present[item.uid] = true;
                    }
                }
            }

            onScreenWidgetsChanged: syncWidgetModel()
            Component.onCompleted: syncWidgetModel()

            ListModel {
                id: widgetListModel
            }

            function rebuildRegions() {
                const next = [];
                for (let i = 0; i < widgetRepeater.count; i++) {
                    const item = widgetRepeater.itemAt(i);
                    if (item && item.widgetRegion)
                        next.push(item.widgetRegion);
                }
                screenWin.widgetRegionList = next;
            }

            function openContextMenu(idx, px, py) {
                menuWidgetIndex = idx;
                menuX = Math.max(12, Math.min(Math.max(12, screenWin.width - 228), px));
                menuY = Math.max(12, Math.min(Math.max(12, screenWin.height - 236), py));
                menuOpen = true;
            }

            screen: screenScope.modelData
            surfaceFormat.opaque: false
            color: "transparent"
            focusable: false
            visible: true

            WlrLayershell.namespace: "veyra-desktop-widgets"
            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            Region {
                id: emptyRegion
            }

            Region {
                id: activeWidgetsRegion

                regions: screenWin.widgetRegionList
            }

            // Null mask during editMode allows dragging anywhere; empty Region
            // hides input and rendering on the gaming workspace without tearing
            // down the PanelWindow (avoiding WlrLayershell/ProxyWindowBase teardown crashes).
            mask: root.gamingWorkspaceHidden
                ? emptyRegion
                : (DesktopWidgetRegistry.editMode ? null : activeWidgetsRegion)
            HyprlandWindow.visibleMask: root.gamingWorkspaceHidden
                ? emptyRegion
                : (DesktopWidgetRegistry.editMode ? null : activeWidgetsRegion)

            Connections {
                target: DesktopWidgetRegistry
                function onEditModeChanged() {
                    if (!DesktopWidgetRegistry.editMode) {
                        screenWin.menuOpen = false;
                        screenWin.clearGuides();
                    }
                }
            }

            Connections {
                target: root
                function onGamingWorkspaceHiddenChanged() {
                    if (root.gamingWorkspaceHidden) {
                        screenWin.menuOpen = false;
                        screenWin.clearGuides();
                    }
                }
            }

            Item {
                id: canvasRoot

                anchors.fill: parent
                visible: !root.gamingWorkspaceHidden

                // Dismiss context menu on background click in edit mode
                MouseArea {
                    anchors.fill: parent
                    z: 0
                    enabled: DesktopWidgetRegistry.editMode && screenWin.menuOpen
                    visible: enabled
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: screenWin.menuOpen = false
                }

                // Keying delegates by stable uid inside ListModel prevents destroying and
                // recreating sibling widgets when one instance is added or removed.
                Repeater {
                    id: widgetRepeater

                    model: widgetListModel
                    onItemAdded: Qt.callLater(screenWin.rebuildRegions)
                    onItemRemoved: Qt.callLater(screenWin.rebuildRegions)
                    onCountChanged: Qt.callLater(screenWin.rebuildRegions)

                    delegate: DraggableDesktopWidget {
                        id: widgetDelegate

                        required property string uid
                        required property int registryIndex

                        screenName: screenWin.screenName
                        widgetIndex: widgetDelegate.registryIndex
                        instanceData: screenWin.instanceByUid(widgetDelegate.uid, DesktopWidgetRegistry.revision)
                        mediaApi: sharedMediaApi
                        ecoApi: sharedEcoApi
                        audioApi: sharedAudioApi
                        todosApi: sharedTodosApi
                        systemApi: sharedSystemApi
                        systemSubscribeFn: root.setSystemSubscribed
                        snapFn: screenWin.computeSnap
                        clearGuidesFn: screenWin.clearGuides
                        screenWidth: screenWin.width
                        screenHeight: screenWin.height
                        onContextMenuRequested: (wIdx, sx, sy) => screenWin.openContextMenu(wIdx, sx, sy)
                    }
                }

                // Edit Mode magnetic alignment guides
                Repeater {
                    model: screenWin.activeGuidesV

                    delegate: Rectangle {
                        required property real modelData

                        x: Math.round(modelData)
                        y: 0
                        width: 1
                        height: canvasRoot.height
                        z: 1400
                        visible: DesktopWidgetRegistry.editMode
                        color: Tokens.accent
                        opacity: 0.78
                    }
                }

                Repeater {
                    model: screenWin.activeGuidesH

                    delegate: Rectangle {
                        required property real modelData

                        x: 0
                        y: Math.round(modelData)
                        width: canvasRoot.width
                        height: 1
                        z: 1400
                        visible: DesktopWidgetRegistry.editMode
                        color: Tokens.accent
                        opacity: 0.78
                    }
                }

                // Edit Mode top-center HUD pill
                Item {
                    id: editHud

                    visible: DesktopWidgetRegistry.editMode
                    z: 1500
                    anchors.top: parent.top
                    anchors.topMargin: 56
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitWidth: editHudRow.implicitWidth + 24
                    implicitHeight: 42 + Tokens.buttonShadowOffset

                    Rectangle {
                        x: 0
                        y: Tokens.buttonShadowOffset
                        width: parent.width
                        height: 42
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        x: 0
                        y: 0
                        width: parent.width
                        height: 42
                        radius: Tokens.radiusMd
                        color: Tokens.surface0
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineActive

                        RowLayout {
                            id: editHudRow

                            anchors.centerIn: parent
                            spacing: Tokens.spaceSm

                            SvgIcon {
                                icon: "pixel-layers"
                                crisp: true
                                iconSize: 15
                                iconColor: Tokens.accent
                                flat: true
                            }

                            ThemedText {
                                text: "WIDGET EDIT MODE · Drag (Shift = free) · Corner = scale · Right-click = menu"
                                customSize: Tokens.fontCaption
                                font.family: Tokens.displayFontFamily
                                font.bold: true
                                color: Tokens.textPrimary
                            }

                            VeyraButton {
                                variant: screenWin.snapEnabled ? "secondary" : "ghost"
                                implicitHeight: 28
                                text: screenWin.snapEnabled ? "Snap: ON" : "Snap: OFF"
                                onClicked: {
                                    screenWin.snapEnabled = !screenWin.snapEnabled;
                                    if (!screenWin.snapEnabled)
                                        screenWin.clearGuides();
                                }
                            }

                            VeyraButton {
                                variant: "primary"
                                implicitHeight: 28
                                text: "Done"
                                onClicked: DesktopWidgetRegistry.editMode = false
                            }
                        }
                    }
                }

                // Right-click Neo-Cartoon context menu
                Item {
                    id: contextMenu

                    visible: DesktopWidgetRegistry.editMode && screenWin.menuOpen
                    z: 2000
                    x: screenWin.menuX
                    y: screenWin.menuY
                    width: 216
                    height: menuCol.implicitHeight + 16 + Tokens.cardShadowOffset

                    Rectangle {
                        x: 0
                        y: Tokens.cardShadowOffset
                        width: parent.width
                        height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                        radius: Tokens.radiusMd
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        anchors.fill: parent
                        anchors.bottomMargin: Tokens.cardShadowOffset
                        radius: Tokens.radiusMd
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong

                        ColumnLayout {
                            id: menuCol

                            anchors.fill: parent
                            anchors.margins: 8
                            spacing: 4

                            // Quick opacity presets (100% / 85% / 70% / 50%)
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.bottomMargin: 4
                                spacing: 4

                                ThemedText {
                                    Layout.leftMargin: 4
                                    text: "OPACITY"
                                    customSize: Tokens.fontMicro
                                    font.family: Tokens.displayFontFamily
                                    font.bold: true
                                    color: Tokens.textMuted
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4

                                    Repeater {
                                        model: [
                                            { "label": "100%", "value": 1.0 },
                                            { "label": "85%", "value": 0.85 },
                                            { "label": "70%", "value": 0.70 },
                                            { "label": "50%", "value": 0.50 }
                                        ]

                                        delegate: Rectangle {
                                            id: opChip

                                            required property var modelData
                                            readonly property bool selected: Math.abs(screenWin.menuWidgetOpacity - modelData.value) < 0.02

                                            Layout.fillWidth: true
                                            implicitHeight: 24
                                            radius: Tokens.radiusSm
                                            color: opChip.selected
                                                ? Tokens.accent
                                                : (opChipMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface0)
                                            border.width: Tokens.outlineWidth
                                            border.color: opChip.selected || opChipMouse.containsMouse
                                                ? Tokens.accent
                                                : Tokens.outlineSubtle

                                            ThemedText {
                                                anchors.centerIn: parent
                                                text: opChip.modelData.label
                                                customSize: Tokens.fontMicro
                                                font.family: Tokens.displayFontFamily
                                                font.bold: true
                                                color: opChip.selected ? Tokens.surface0 : Tokens.textPrimary
                                            }

                                            MouseArea {
                                                id: opChipMouse

                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    SettingsService.playUiSound("ui-tick");
                                                    const idx = screenWin.menuWidgetIndex;
                                                    screenWin.menuOpen = false;
                                                    DesktopWidgetRegistry.updateWidgetData(screenWin.screenName, idx, {
                                                        "opacity": opChip.modelData.value
                                                    });
                                                }
                                            }
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Tokens.outlineSubtle
                            }

                            Repeater {
                                model: [
                                    { "id": "reset", "label": "Reset layout & opacity", "icon": "pixel-refresh", "danger": false },
                                    { "id": "raise", "label": "Raise", "icon": "pixel-chevron-down", "danger": false },
                                    { "id": "lower", "label": "Lower", "icon": "pixel-chevron-down", "danger": false },
                                    { "id": "remove", "label": "Remove", "icon": "pixel-trash", "danger": true }
                                ]

                                delegate: Rectangle {
                                    id: menuItem

                                    required property var modelData

                                    Layout.fillWidth: true
                                    implicitHeight: 32
                                    radius: Tokens.radiusSm
                                    color: itemMouse.containsMouse
                                        ? (modelData.danger ? Tokens.dangerTint : Tokens.surfaceAccentWarm)
                                        : "transparent"
                                    border.width: itemMouse.containsMouse ? Tokens.outlineWidth : 0
                                    border.color: modelData.danger ? Tokens.danger : Tokens.outlineActive

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: 8
                                        anchors.rightMargin: 8
                                        spacing: 8

                                        SvgIcon {
                                            icon: menuItem.modelData.icon
                                            crisp: true
                                            iconSize: 13
                                            flat: true
                                            rotation: menuItem.modelData.id === "raise" ? 180 : 0
                                            iconColor: menuItem.modelData.danger
                                                ? Tokens.danger
                                                : (itemMouse.containsMouse ? Tokens.accent : Tokens.textMuted)
                                        }

                                        ThemedText {
                                            Layout.fillWidth: true
                                            text: menuItem.modelData.label
                                            customSize: Tokens.fontCaption
                                            font.weight: Font.DemiBold
                                            color: menuItem.modelData.danger ? Tokens.danger : Tokens.textPrimary
                                            elide: Text.ElideRight
                                        }
                                    }

                                    MouseArea {
                                        id: itemMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const idx = screenWin.menuWidgetIndex;
                                            screenWin.menuOpen = false;
                                            if (menuItem.modelData.id === "reset")
                                                DesktopWidgetRegistry.resetWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "raise")
                                                DesktopWidgetRegistry.raiseWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "lower")
                                                DesktopWidgetRegistry.lowerWidget(screenWin.screenName, idx);
                                            else if (menuItem.modelData.id === "remove")
                                                DesktopWidgetRegistry.removeWidget(screenWin.screenName, idx);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
                    }
                }
            }
        }
    }
}
