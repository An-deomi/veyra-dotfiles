pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services

// Persistent per-monitor registry for active desktop widget instances.
// Stored at ~/.local/state/veyra/desktop_widgets.json with zero idle polling
// or file watchers; edits are debounced and written atomically via write_text.py.
Item {
    id: root

    readonly property string statePath: XdgPaths.stateDir + "/desktop_widgets.json"
    readonly property int schemaVersion: 1

    property bool editMode: false
    property bool loaded: false
    property var monitorWidgets: ({})
    property int revision: 0
    property int _uidSeq: 0
    property bool writeBlocked: false
    property bool _suppressEditModeSync: false

    readonly property int totalWidgetCount: {
        const _rev = root.revision;
        const map = root.monitorWidgets || {};
        let total = 0;
        const keys = Object.keys(map);
        for (let i = 0; i < keys.length; i++) {
            const list = map[keys[i]];
            if (Array.isArray(list))
                total += list.length;
        }
        return total + (_rev * 0);
    }
    readonly property bool hasActiveWidgets: totalWidgetCount > 0

    signal widgetsChanged()

    function generateUid() {
        _uidSeq += 1;
        return "dw_" + Date.now() + "_" + _uidSeq;
    }

    function isPlainObject(val) {
        return val !== null && typeof val === "object" && !Array.isArray(val);
    }

    function clampScale(val) {
        const num = Number(val);
        if (!Number.isFinite(num))
            return 1.0;
        return Math.round(Math.max(0.5, Math.min(2.5, num)) * 100) / 100;
    }

    function clampOpacity(val) {
        const num = Number(val);
        if (!Number.isFinite(num))
            return 1.0;
        return Math.round(Math.max(0.25, Math.min(1.0, num)) * 100) / 100;
    }

    function defaultPositionForIndex(idx) {
        const step = Math.max(0, Number(idx) || 0) % 5;
        return {
            "x": 80 + step * 32,
            "y": 96 + step * 32
        };
    }

    function defaultScreenName() {
        if (Quickshell.screens && Quickshell.screens.length > 0) {
            const name = String(Quickshell.screens[0].name || "");
            if (name !== "")
                return name;
        }
        return "default";
    }

    function normalizeInstance(raw, fallbackIndex) {
        if (!isPlainObject(raw))
            return null;
        const pid = String(raw.pluginId || "").trim();
        if (pid === "")
            return null;
        const rawUid = typeof raw.uid === "string" ? raw.uid.trim() : "";
        const uid = rawUid !== "" ? rawUid : generateUid();
        const pos = defaultPositionForIndex(fallbackIndex);
        const xVal = Number(raw.x);
        const yVal = Number(raw.y);
        const zVal = Number(raw.zIndex);
        const dataCopy = isPlainObject(raw.widgetData) ? Object.assign({}, raw.widgetData) : {};
        return {
            "uid": uid,
            "pluginId": pid,
            "x": Number.isFinite(xVal) ? Math.round(xVal) : pos.x,
            "y": Number.isFinite(yVal) ? Math.round(yVal) : pos.y,
            "scale": clampScale(raw.scale !== undefined ? raw.scale : 1.0),
            "opacity": clampOpacity(raw.opacity !== undefined ? raw.opacity : 1.0),
            "zIndex": Number.isFinite(zVal) ? Math.round(zVal) : fallbackIndex,
            "widgetData": dataCopy
        };
    }

    function normalizeZIndices(list) {
        const indexed = list.map((entry, idx) => ({
            "entry": entry,
            "idx": idx,
            "z": Number.isFinite(Number(entry.zIndex)) ? Number(entry.zIndex) : idx
        }));
        indexed.sort((a, b) => (a.z !== b.z ? a.z - b.z : a.idx - b.idx));
        for (let i = 0; i < indexed.length; i++)
            indexed[i].entry.zIndex = i;
        return list;
    }

    function cloneMap() {
        const src = root.monitorWidgets || {};
        const next = {};
        const keys = Object.keys(src);
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            const list = src[k];
            if (!Array.isArray(list))
                continue;
            next[k] = list.map((item) => ({
                "uid": (typeof item.uid === "string" && item.uid !== "") ? item.uid : generateUid(),
                "pluginId": item.pluginId,
                "x": item.x,
                "y": item.y,
                "scale": item.scale,
                "opacity": clampOpacity(item.opacity !== undefined ? item.opacity : 1.0),
                "zIndex": item.zIndex,
                "widgetData": isPlainObject(item.widgetData) ? Object.assign({}, item.widgetData) : {}
            }));
        }
        return next;
    }

    function commitMap(nextMap) {
        root.monitorWidgets = nextMap;
        root.revision += 1;
        root.widgetsChanged();
        if (root.totalWidgetCount === 0 && root.editMode)
            root.editMode = false;
        scheduleSave();
    }

    function scheduleSave() {
        if (XdgPaths.safeTestMode || root.writeBlocked || !root.loaded)
            return;
        saveTimer.restart();
    }

    function widgetsForScreen(screenName) {
        const _rev = root.revision;
        const key = String(screenName || "");
        const map = root.monitorWidgets || {};
        const list = map[key];
        return Array.isArray(list) ? list : ([]);
    }

    function countForPlugin(pluginId, screenName) {
        const _rev = root.revision;
        const targetId = String(pluginId || "");
        const map = root.monitorWidgets || {};
        let count = 0;
        const keys = (screenName !== undefined && screenName !== null && String(screenName) !== "")
            ? [String(screenName)]
            : Object.keys(map);
        for (let i = 0; i < keys.length; i++) {
            const list = map[keys[i]];
            if (!Array.isArray(list))
                continue;
            for (let j = 0; j < list.length; j++) {
                if (list[j] && list[j].pluginId === targetId)
                    count += 1;
            }
        }
        return count + (_rev * 0);
    }

    function addWidget(pluginId, screenName, options) {
        const pid = String(pluginId || "").trim();
        if (pid === "")
            return -1;
        const targetScreen = (screenName !== undefined && screenName !== null && String(screenName) !== "")
            ? String(screenName)
            : defaultScreenName();
        const opts = isPlainObject(options) ? options : {};
        const meta = PluginService.findDesktopWidget(pid);
        const nextMap = cloneMap();
        const list = Array.isArray(nextMap[targetScreen]) ? nextMap[targetScreen] : [];
        let maxZ = -1;
        for (let i = 0; i < list.length; i++) {
            const z = Number(list[i].zIndex);
            if (Number.isFinite(z) && z > maxZ)
                maxZ = z;
        }
        const pos = defaultPositionForIndex(list.length);
        const seedData = isPlainObject(opts.widgetData)
            ? Object.assign({}, opts.widgetData)
            : (meta && isPlainObject(meta.defaultData) ? Object.assign({}, meta.defaultData) : {});
        const entry = {
            "uid": generateUid(),
            "pluginId": pid,
            "x": Number.isFinite(Number(opts.x)) ? Math.round(Number(opts.x)) : pos.x,
            "y": Number.isFinite(Number(opts.y)) ? Math.round(Number(opts.y)) : pos.y,
            "scale": clampScale(opts.scale !== undefined ? opts.scale : 1.0),
            "opacity": clampOpacity(opts.opacity !== undefined ? opts.opacity : 1.0),
            "zIndex": maxZ + 1,
            "widgetData": seedData
        };
        list.push(entry);
        nextMap[targetScreen] = normalizeZIndices(list);
        commitMap(nextMap);
        return list.length - 1;
    }

    function removeWidget(screenName, widgetIndex) {
        const targetScreen = String(screenName || "");
        const idx = Number(widgetIndex);
        if (!Number.isInteger(idx) || idx < 0)
            return false;
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || idx >= list.length)
            return false;
        list.splice(idx, 1);
        if (list.length === 0)
            delete nextMap[targetScreen];
        else
            nextMap[targetScreen] = normalizeZIndices(list);
        commitMap(nextMap);
        return true;
    }

    function removeWidgetsByPlugin(pluginId, screenName) {
        const targetId = String(pluginId || "");
        if (targetId === "")
            return;
        const nextMap = cloneMap();
        const keys = (screenName !== undefined && screenName !== null && String(screenName) !== "")
            ? [String(screenName)]
            : Object.keys(nextMap);
        let changed = false;
        for (let i = 0; i < keys.length; i++) {
            const k = keys[i];
            const list = nextMap[k];
            if (!Array.isArray(list))
                continue;
            const filtered = list.filter((item) => item && item.pluginId !== targetId);
            if (filtered.length !== list.length) {
                changed = true;
                if (filtered.length === 0)
                    delete nextMap[k];
                else
                    nextMap[k] = normalizeZIndices(filtered);
            }
        }
        if (changed)
            commitMap(nextMap);
    }

    function togglePluginOnScreen(pluginId, screenName, enabled) {
        const targetScreen = (screenName !== undefined && screenName !== null && String(screenName) !== "")
            ? String(screenName)
            : defaultScreenName();
        if (enabled) {
            if (countForPlugin(pluginId, targetScreen) === 0)
                addWidget(pluginId, targetScreen);
        } else {
            removeWidgetsByPlugin(pluginId, targetScreen);
        }
    }

    function updateWidgetData(screenName, widgetIndex, props) {
        const targetScreen = String(screenName || "");
        const idx = Number(widgetIndex);
        if (!Number.isInteger(idx) || idx < 0 || !isPlainObject(props))
            return false;
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || idx >= list.length)
            return false;
        const item = list[idx];
        let changed = false;

        if (props.x !== undefined && Number.isFinite(Number(props.x))) {
            const nextX = Math.round(Number(props.x));
            if (item.x !== nextX) {
                item.x = nextX;
                changed = true;
            }
        }
        if (props.y !== undefined && Number.isFinite(Number(props.y))) {
            const nextY = Math.round(Number(props.y));
            if (item.y !== nextY) {
                item.y = nextY;
                changed = true;
            }
        }
        if (props.scale !== undefined) {
            const nextScale = clampScale(props.scale);
            if (Math.abs(item.scale - nextScale) > 0.001) {
                item.scale = nextScale;
                changed = true;
            }
        }
        if (props.opacity !== undefined) {
            const nextOpacity = clampOpacity(props.opacity);
            const curOpacity = clampOpacity(item.opacity !== undefined ? item.opacity : 1.0);
            if (Math.abs(curOpacity - nextOpacity) > 0.001) {
                item.opacity = nextOpacity;
                changed = true;
            }
        }
        if (props.zIndex !== undefined && Number.isFinite(Number(props.zIndex))) {
            const nextZ = Math.round(Number(props.zIndex));
            if (item.zIndex !== nextZ) {
                item.zIndex = nextZ;
                changed = true;
            }
        }

        const nextData = isPlainObject(item.widgetData) ? Object.assign({}, item.widgetData) : {};
        let dataChanged = false;
        if (isPlainObject(props.widgetData)) {
            const wdKeys = Object.keys(props.widgetData);
            for (let i = 0; i < wdKeys.length; i++) {
                const k = wdKeys[i];
                if (nextData[k] !== props.widgetData[k]) {
                    nextData[k] = props.widgetData[k];
                    dataChanged = true;
                }
            }
        }
        const reservedKeys = { "uid": true, "pluginId": true, "x": true, "y": true, "scale": true, "opacity": true, "zIndex": true, "widgetData": true };
        const pKeys = Object.keys(props);
        for (let i = 0; i < pKeys.length; i++) {
            const k = pKeys[i];
            if (reservedKeys[k])
                continue;
            if (nextData[k] !== props[k]) {
                nextData[k] = props[k];
                dataChanged = true;
            }
        }
        if (dataChanged) {
            item.widgetData = nextData;
            changed = true;
        }

        if (!changed)
            return false;
        commitMap(nextMap);
        return true;
    }

    function raiseWidget(screenName, widgetIndex) {
        const targetScreen = String(screenName || "");
        const idx = Number(widgetIndex);
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || !Number.isInteger(idx) || idx < 0 || idx >= list.length)
            return;
        let maxZ = 0;
        for (let i = 0; i < list.length; i++) {
            const z = Number(list[i].zIndex);
            if (Number.isFinite(z) && z > maxZ)
                maxZ = z;
        }
        list[idx].zIndex = maxZ + 1;
        nextMap[targetScreen] = normalizeZIndices(list);
        commitMap(nextMap);
    }

    function lowerWidget(screenName, widgetIndex) {
        const targetScreen = String(screenName || "");
        const idx = Number(widgetIndex);
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || !Number.isInteger(idx) || idx < 0 || idx >= list.length)
            return;
        let minZ = 0;
        for (let i = 0; i < list.length; i++) {
            const z = Number(list[i].zIndex);
            if (Number.isFinite(z) && z < minZ)
                minZ = z;
        }
        list[idx].zIndex = minZ - 1;
        nextMap[targetScreen] = normalizeZIndices(list);
        commitMap(nextMap);
    }

    function resetWidget(screenName, widgetIndex) {
        const pos = defaultPositionForIndex(widgetIndex);
        updateWidgetData(screenName, widgetIndex, {
            "x": pos.x,
            "y": pos.y,
            "scale": 1.0,
            "opacity": 1.0
        });
    }

    function applyLoadedJson(rawText) {
        const trimmed = String(rawText || "").trim();
        if (trimmed === "") {
            root.monitorWidgets = ({});
            root.revision += 1;
            root.loaded = true;
            return;
        }
        try {
            const parsed = JSON.parse(trimmed);
            if (!isPlainObject(parsed))
                throw new Error("Root JSON value must be an object");
            const sourceMap = isPlainObject(parsed.monitors) ? parsed.monitors : parsed;
            const normalized = {};
            const keys = Object.keys(sourceMap);
            for (let i = 0; i < keys.length; i++) {
                const screenKey = keys[i];
                if (screenKey === "schemaVersion" || screenKey === "version")
                    continue;
                const rawList = sourceMap[screenKey];
                if (!Array.isArray(rawList))
                    continue;
                const cleanList = [];
                for (let j = 0; j < rawList.length; j++) {
                    const inst = normalizeInstance(rawList[j], cleanList.length);
                    if (inst !== null)
                        cleanList.push(inst);
                }
                if (cleanList.length > 0)
                    normalized[screenKey] = normalizeZIndices(cleanList);
            }
            root.monitorWidgets = normalized;
            root.revision += 1;
            root.widgetsChanged();
        } catch (err) {
            console.warn("Veyra DesktopWidgetRegistry: could not parse desktop_widgets.json; keeping it untouched:", err);
            root.writeBlocked = true;
            root.monitorWidgets = ({});
            root.revision += 1;
        }
        root.loaded = true;
    }

    function reloadFromDisk() {
        if (!saverProc.running && !saveTimer.running)
            stateFile.reload();
    }

    function setEditModeLocal(enabled) {
        const next = Boolean(enabled);
        if (root.editMode === next)
            return;
        root._suppressEditModeSync = true;
        root.editMode = next;
        root._suppressEditModeSync = false;
    }

    onEditModeChanged: {
        if (XdgPaths.standaloneWindowMode && !root._suppressEditModeSync) {
            syncEditModeProc.command = [
                "qs", "-p", Quickshell.shellDir,
                "ipc", "call", "veyraSync", "setDesktopEditMode",
                root.editMode ? "true" : "false"
            ];
            syncEditModeProc.startDetached();
        }
    }

    FileView {
        id: stateFile

        path: root.statePath
        watchChanges: false
        printErrors: false
        onLoaded: root.applyLoadedJson(text())
        onLoadFailed: {
            root.monitorWidgets = ({});
            root.revision += 1;
            root.loaded = true;
        }
    }

    Timer {
        id: saveTimer

        interval: 120
        repeat: false
        onTriggered: {
            if (XdgPaths.safeTestMode || root.writeBlocked)
                return;
            if (saverProc.running) {
                saveTimer.restart();
                return;
            }
            const payload = {
                "schemaVersion": root.schemaVersion,
                "monitors": root.monitorWidgets || ({})
            };
            saverProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/write_text.py",
                root.statePath,
                "600"
            ];
            saverProc.running = true;
            saverProc.write(JSON.stringify(payload) + "\n");
        }
    }

    Process {
        id: syncDesktopWidgetsProc

        command: ["qs", "-p", Quickshell.shellDir, "ipc", "call", "veyraSync", "reloadDesktopWidgets"]
    }

    Process {
        id: syncEditModeProc
    }

    Process {
        id: saverProc

        stdinEnabled: true
        onExited: (exitCode) => {
            if (exitCode === 0 && XdgPaths.standaloneWindowMode && !saveTimer.running)
                syncDesktopWidgetsProc.startDetached();
        }
    }
}
