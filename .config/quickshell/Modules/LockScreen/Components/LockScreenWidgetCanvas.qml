import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services

// Shared lock-screen plugin widget canvas rendered inside BOTH WlSessionLockSurface
// (editorMode: false) and LockScreenEditorWindow (editorMode: true).
// Reuses Veyra's exact desktop widget pluginApi contract so any installed desktop
// plugin (pixel-moon, pixel-weather, pixel-clock, vinyl-player, etc.) works natively.
Item {
    id: root

    property string screenName: ""
    property bool editorMode: false
    property bool activeSurface: true
    property bool pauseAnimations: false
    property bool gridSnap: true
    property var snapFn: null
    property var clearGuidesFn: null
    // In live lock mode, stagger and load widgets asynchronously AFTER the first
    // WlSessionLockSurface frame commits so SUPER+L locks instantaneously.
    property int loadBudget: editorMode ? 999 : 0

    readonly property var screenWidgets: LockScreenWidgetRegistry.widgetsForScreen(root.screenName)

    function syncModel() {
        const list = root.screenWidgets || [];
        const indexByUid = ({});
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (item && typeof item.uid === "string" && item.uid !== "")
                indexByUid[item.uid] = i;
        }
        for (let m = widgetModel.count - 1; m >= 0; m--) {
            const row = widgetModel.get(m);
            if (indexByUid[row.uid] === undefined)
                widgetModel.remove(m, 1);
        }
        const present = ({});
        for (let m = 0; m < widgetModel.count; m++) {
            const row = widgetModel.get(m);
            const uid = String(row.uid);
            present[uid] = true;
            const targetIdx = indexByUid[uid];
            if (row.registryIndex !== targetIdx)
                widgetModel.setProperty(m, "registryIndex", targetIdx);
        }
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            if (!item || typeof item.uid !== "string" || item.uid === "")
                continue;
            if (!present[item.uid]) {
                widgetModel.append({ "uid": item.uid, "registryIndex": i });
                present[item.uid] = true;
            }
        }
    }

    function instanceByUid(uid, _rev) {
        void _rev;
        const list = root.screenWidgets || [];
        for (let i = 0; i < list.length; i++) {
            if (list[i] && String(list[i].uid || "") === uid)
                return list[i];
        }
        return null;
    }

    Component.onCompleted: {
        syncModel();
        if (!root.editorMode && root.activeSurface && widgetModel.count > 0)
            staggerStartTimer.restart();
    }
    onScreenWidgetsChanged: {
        syncModel();
        if (!root.editorMode && root.activeSurface && root.loadBudget < widgetModel.count)
            staggerStepTimer.restart();
    }
    onActiveSurfaceChanged: {
        if (root.activeSurface) {
            lockTodoFile.reload();
            if (!root.editorMode) {
                root.loadBudget = 0;
                if (widgetModel.count > 0)
                    staggerStartTimer.restart();
            }
        } else if (!root.editorMode) {
            staggerStartTimer.stop();
            staggerStepTimer.stop();
            root.loadBudget = 0;
        }
    }

    Timer {
        id: staggerStartTimer

        interval: 280
        repeat: false
        onTriggered: {
            if (!root.activeSurface || root.editorMode)
                return;
            root.loadBudget = 1;
            if (root.loadBudget < widgetModel.count)
                staggerStepTimer.restart();
        }
    }

    Timer {
        id: staggerStepTimer

        interval: 100
        repeat: true
        onTriggered: {
            if (!root.activeSurface || root.editorMode || root.loadBudget >= widgetModel.count) {
                stop();
                return;
            }
            root.loadBudget += 1;
        }
    }

    ListModel {
        id: widgetModel
    }

    // Shared reactive media facade backed by MprisService
    QtObject {
        id: lockMediaApi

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

    // Eco facade: on the live lock screen (!editorMode), enable Eco Max so
    // lock-screen Canvas widgets render crisp frame 1 + stay interactive on click
    // without burning continuous GUI-thread CPU while locked.
    QtObject {
        id: lockEcoApi

        readonly property bool active: !root.editorMode || SystemInfoService.ecoVisualsActive
        readonly property string level: !root.editorMode ? "max" : (SettingsService.autoBatteryEcoLevel || "balanced")
        readonly property bool isMax: !root.editorMode || (SystemInfoService.ecoVisualsActive && level === "max")
        readonly property string powerProfile: SystemInfoService.effectivePowerProfile
        readonly property bool powerSaver: powerProfile === "power-saver"
        readonly property bool animationsEnabled: HyprlandService.enableAnimations && !isMax
        readonly property bool screenLocked: AppState.screenLocked
        readonly property bool desktopCovered: !root.activeSurface || root.pauseAnimations
    }

    QtObject {
        id: lockAudioApi

        readonly property var bars: CavaService.cavaData
        readonly property bool active: CavaService.isCavaActive
        readonly property bool hasSignal: CavaService.hasAudioSignal
        readonly property bool isPlaying: MprisService.isPlaying
        readonly property bool anyAudio: SettingsService.desktopCavaAnyAudio
        readonly property bool subscribed: false
        function setSubscribed(_want) {}
    }

    // Read-only todo.json facade (zero idle file watchers; refreshed when lock/editor activates)
    FileView {
        id: lockTodoFile

        path: XdgPaths.dataDir + "/todo.json"
        watchChanges: false
        printErrors: false
        onLoaded: lockTodosApi.applyRawJson(text())
        onLoadFailed: lockTodosApi.applyEmpty()
    }

    QtObject {
        id: lockTodosApi

        property var items: []
        property int revision: 0
        property bool loaded: false

        readonly property int totalCount: items.length
        readonly property int doneCount: {
            const _rev = revision;
            let n = 0;
            for (let i = 0; i < items.length; i++) {
                if (items[i] && items[i].done)
                    n += 1;
            }
            return n + (_rev * 0);
        }
        readonly property int completedCount: doneCount
        readonly property int openCount: Math.max(0, totalCount - doneCount)

        function applyEmpty() {
            items = [];
            revision += 1;
            loaded = true;
        }

        function applyRawJson(rawText) {
            const trimmed = String(rawText || "").trim();
            if (trimmed === "") {
                applyEmpty();
                return;
            }
            try {
                const parsed = JSON.parse(trimmed);
                const out = [];
                if (Array.isArray(parsed)) {
                    for (let i = 0; i < parsed.length; i++) {
                        const t = parsed[i];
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
                }
                items = out;
                revision += 1;
                loaded = true;
            } catch (_err) {
                applyEmpty();
            }
        }

        function toggleTodo(_idx) {}
        function addTodo(_text) {}
        function refresh() {
            lockTodoFile.reload();
        }
    }

    QtObject {
        id: lockSystemApi

        readonly property int cpuPercent: Math.round(Number(SystemStats.cpuUsage || 0))
        readonly property real memUsedGb: Math.round(Number(SystemStats.memUsed || 0) * 10) / 10
        readonly property real memTotalGb: {
            const parsed = parseFloat(String(SystemStats.memTotal || "0"));
            return (Number.isFinite(parsed) && parsed > 0) ? (Math.round(parsed * 10) / 10) : 0;
        }
        readonly property int memPercent: memTotalGb > 0
            ? Math.round(Math.max(0, Math.min(100, (memUsedGb / memTotalGb) * 100)))
            : 0
        readonly property int cpuTempC: -1
        readonly property int batteryPercent: SystemInfoService.batteryLevel
        readonly property bool hasBattery: SystemInfoService.hasBattery
        readonly property string batteryStatus: SystemInfoService.batteryStatus
        readonly property string powerProfile: SystemInfoService.effectivePowerProfile
        readonly property real downloadBps: NetSpeedService.downloadBps
        readonly property real uploadBps: NetSpeedService.uploadBps
        readonly property bool active: root.activeSurface
        readonly property var history: []
        readonly property bool subscribed: false
        function setSubscribed(_want) {}
    }

    Repeater {
        id: widgetRepeater

        model: widgetModel

        delegate: Item {
            id: host

            required property string uid
            required property int registryIndex

            readonly property var instanceData: root.instanceByUid(host.uid, LockScreenWidgetRegistry.revision)
            readonly property string pluginId: instanceData && instanceData.pluginId ? String(instanceData.pluginId) : ""
            readonly property var pluginMeta: {
                const _list = PluginService.desktopWidgets;
                return _list ? PluginService.findDesktopWidget(host.pluginId) : null;
            }
            readonly property string pluginName: pluginMeta && pluginMeta.name ? String(pluginMeta.name) : host.pluginId
            readonly property string pluginDir: pluginMeta && pluginMeta.dir ? String(pluginMeta.dir) : ""
            readonly property string entryUrl: pluginMeta && pluginMeta.entryUrl ? String(pluginMeta.entryUrl) : ""
            readonly property real baseWidth: pluginMeta && pluginMeta.defaultWidth ? Number(pluginMeta.defaultWidth) : 240
            readonly property real baseHeight: pluginMeta && pluginMeta.defaultHeight ? Number(pluginMeta.defaultHeight) : 180
            readonly property var widgetData: (instanceData && instanceData.widgetData && typeof instanceData.widgetData === "object")
                ? instanceData.widgetData
                : ({})

            property real liveX: instanceData && instanceData.x !== undefined ? Number(instanceData.x) : 64
            property real liveY: instanceData && instanceData.y !== undefined ? Number(instanceData.y) : 112
            property real liveScale: instanceData && instanceData.scale !== undefined ? Number(instanceData.scale) : 1.0
            property real liveOpacity: instanceData && instanceData.opacity !== undefined
                ? LockScreenWidgetRegistry.clampOpacity(instanceData.opacity)
                : 1.0
            property bool isDragging: false
            property bool isResizing: false

            function syncFromData() {
                if (isDragging || isResizing || !instanceData)
                    return;
                if (instanceData.x !== undefined && Number.isFinite(Number(instanceData.x)))
                    liveX = Number(instanceData.x);
                if (instanceData.y !== undefined && Number.isFinite(Number(instanceData.y)))
                    liveY = Number(instanceData.y);
                if (instanceData.scale !== undefined && Number.isFinite(Number(instanceData.scale)))
                    liveScale = LockScreenWidgetRegistry.clampScale(instanceData.scale);
                if (instanceData.opacity !== undefined && Number.isFinite(Number(instanceData.opacity)))
                    liveOpacity = LockScreenWidgetRegistry.clampOpacity(instanceData.opacity);
                else
                    liveOpacity = 1.0;
            }

            onInstanceDataChanged: syncFromData()

            width: Math.round(baseWidth * liveScale)
            height: Math.round(baseHeight * liveScale)
            x: Math.max(0, Math.min(Math.max(0, root.width - width), liveX))
            y: Math.max(0, Math.min(Math.max(0, root.height - height), liveY))
            z: ((instanceData && Number(instanceData.zIndex)) || 0) + ((isDragging || isResizing) ? 1000 : 0)

            QtObject {
                id: lockPluginApi

                readonly property string pluginId: host.pluginId
                readonly property string pluginDir: host.pluginDir
                readonly property string screenName: root.screenName
                readonly property int widgetIndex: host.registryIndex
                readonly property var widgetData: host.widgetData
                readonly property bool editMode: root.editorMode
                readonly property real widgetScale: host.liveScale
                readonly property var tokens: Tokens
                readonly property var theme: ThemeService
                readonly property var colors: Theme
                readonly property var media: lockMediaApi
                readonly property var eco: lockEcoApi
                readonly property var audio: lockAudioApi
                readonly property var todos: lockTodosApi
                readonly property var system: lockSystemApi

                function updateWidgetData(props) {
                    LockScreenWidgetRegistry.updateWidgetData(root.screenName, host.registryIndex, {
                        "widgetData": props
                    });
                }

                function playUiSound(kind) {
                    SettingsService.playUiSound(kind);
                }
            }

            Item {
                width: host.baseWidth
                height: host.baseHeight
                transformOrigin: Item.TopLeft
                scale: host.liveScale

                Loader {
                    id: pluginLoader

                    readonly property bool shouldLoad: host.entryUrl !== "" && (root.editorMode || host.registryIndex < root.loadBudget)
                    property string _loadedUrl: ""

                    function syncSource() {
                        if (!shouldLoad) {
                            if (_loadedUrl !== "") {
                                _loadedUrl = "";
                                setSource("");
                            }
                            return;
                        }
                        if (_loadedUrl === host.entryUrl && status !== Loader.Null)
                            return;
                        _loadedUrl = host.entryUrl;
                        // Inject pluginApi before Component.onCompleted so plugins paint their saved scene once (no double render).
                        setSource(host.entryUrl, { "pluginApi": lockPluginApi });
                    }

                    anchors.fill: parent
                    asynchronous: !root.editorMode
                    active: shouldLoad
                    opacity: status === Loader.Ready ? host.liveOpacity : 0
                    Component.onCompleted: syncSource()
                    onShouldLoadChanged: syncSource()
                    Connections {
                        target: host
                        function onEntryUrlChanged() {
                            pluginLoader.syncSource();
                        }
                    }
                    Behavior on opacity {
                        enabled: !root.editorMode
                        NumberAnimation {
                            duration: 180
                            easing.type: Easing.OutCubic
                        }
                    }
                    onLoaded: {
                        if (item && "pluginApi" in item && item.pluginApi !== lockPluginApi)
                            item.pluginApi = lockPluginApi;
                    }
                }
            }

            // Editor overlay chrome (drag-to-move, scale handle, remove & opacity cycle)
            Rectangle {
                anchors.fill: parent
                anchors.margins: -4
                visible: root.editorMode
                radius: Tokens.radiusMd
                color: host.isDragging || host.isResizing ? Qt.rgba(Tokens.accent.r, Tokens.accent.g, Tokens.accent.b, 0.14) : "transparent"
                border.width: 2
                border.color: host.isDragging || host.isResizing ? Tokens.accent : Tokens.outlineActive

                MouseArea {
                    id: dragArea

                    property real pressSceneX: 0
                    property real pressSceneY: 0
                    property real startX: 0
                    property real startY: 0

                    anchors.fill: parent
                    enabled: root.editorMode
                    cursorShape: host.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    onPressed: (mouse) => {
                        const pt = dragArea.mapToItem(root, mouse.x, mouse.y);
                        pressSceneX = pt.x;
                        pressSceneY = pt.y;
                        startX = host.liveX;
                        startY = host.liveY;
                        host.isDragging = true;
                        LockScreenWidgetRegistry.bringToFront(root.screenName, host.registryIndex);
                    }
                    onPositionChanged: (mouse) => {
                        if (!host.isDragging)
                            return;
                        const pt = dragArea.mapToItem(root, mouse.x, mouse.y);
                        let nx = Math.max(0, Math.min(Math.max(0, root.width - host.width), startX + (pt.x - pressSceneX)));
                        let ny = Math.max(0, Math.min(Math.max(0, root.height - host.height), startY + (pt.y - pressSceneY)));
                        if (root.gridSnap && typeof root.snapFn === "function") {
                            const snapped = root.snapFn(nx, ny, host.width, host.height);
                            nx = snapped.x;
                            ny = snapped.y;
                        }
                        host.liveX = Math.round(nx);
                        host.liveY = Math.round(ny);
                    }
                    onReleased: {
                        if (!host.isDragging)
                            return;
                        host.isDragging = false;
                        if (typeof root.clearGuidesFn === "function")
                            root.clearGuidesFn();
                        LockScreenWidgetRegistry.updateWidgetData(root.screenName, host.registryIndex, {
                            "x": Math.round(host.liveX),
                            "y": Math.round(host.liveY)
                        });
                    }
                }

                // Top-left plugin name pill
                Rectangle {
                    x: 8
                    y: -12
                    height: 22
                    width: nameLabel.implicitWidth + 14
                    radius: Tokens.radiusSm
                    color: Tokens.surface0
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineActive

                    ThemedText {
                        id: nameLabel

                        anchors.centerIn: parent
                        text: host.pluginName
                        customSize: 10
                        font.bold: true
                        color: Tokens.textPrimary
                    }
                }

                // Top-right quick controls (Opacity cycle + Remove)
                Row {
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    y: -12
                    spacing: 4

                    Rectangle {
                        height: 22
                        width: opLabel.implicitWidth + 12
                        radius: Tokens.radiusSm
                        color: Tokens.surface1
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineStrong

                        ThemedText {
                            id: opLabel

                            anchors.centerIn: parent
                            text: Math.round(host.liveOpacity * 100) + "%"
                            customSize: 10
                            font.bold: true
                            color: Tokens.textPrimary
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                const steps = [1.0, 0.85, 0.7, 0.5];
                                let nextOp = 1.0;
                                for (let i = 0; i < steps.length; i++) {
                                    if (Math.abs(host.liveOpacity - steps[i]) < 0.05) {
                                        nextOp = steps[(i + 1) % steps.length];
                                        break;
                                    }
                                }
                                host.liveOpacity = nextOp;
                                LockScreenWidgetRegistry.updateWidgetData(root.screenName, host.registryIndex, {
                                    "opacity": nextOp
                                });
                            }
                        }
                    }

                    Rectangle {
                        width: 22
                        height: 22
                        radius: Tokens.radiusSm
                        color: Tokens.danger
                        border.width: Tokens.outlineWidth
                        border.color: Tokens.outlineContrast

                        ThemedText {
                            anchors.centerIn: parent
                            text: "×"
                            customSize: 13
                            font.bold: true
                            color: Tokens.surface0
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                SettingsService.playUiSound("ui-tick");
                                LockScreenWidgetRegistry.removeWidget(root.screenName, host.registryIndex);
                            }
                        }
                    }
                }

                // Bottom-right corner resize handle
                Rectangle {
                    width: 20
                    height: 20
                    radius: Tokens.radiusSm
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: -6
                    anchors.bottomMargin: -6
                    color: Tokens.accent
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineContrast

                    ThemedText {
                        anchors.centerIn: parent
                        text: "↘"
                        customSize: 11
                        font.bold: true
                        color: Tokens.surface0
                    }

                    MouseArea {
                        id: resizeArea

                        property real startSceneX: 0
                        property real startScale: 1.0

                        anchors.fill: parent
                        cursorShape: Qt.SizeFDiagCursor
                        onPressed: (mouse) => {
                            const pt = resizeArea.mapToItem(root, mouse.x, mouse.y);
                            startSceneX = pt.x;
                            startScale = host.liveScale;
                            host.isResizing = true;
                        }
                        onPositionChanged: (mouse) => {
                            if (!host.isResizing)
                                return;
                            const pt = resizeArea.mapToItem(root, mouse.x, mouse.y);
                            const dx = pt.x - startSceneX;
                            const nextScale = LockScreenWidgetRegistry.clampScale(startScale + dx / Math.max(120, host.baseWidth));
                            host.liveScale = nextScale;
                        }
                        onReleased: {
                            if (!host.isResizing)
                                return;
                            host.isResizing = false;
                            LockScreenWidgetRegistry.updateWidgetData(root.screenName, host.registryIndex, {
                                "scale": host.liveScale
                            });
                        }
                    }
                }
            }
        }
    }
}
