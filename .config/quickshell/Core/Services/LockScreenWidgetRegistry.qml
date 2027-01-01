pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services

// Persistent per-monitor registry for active lock-screen widget instances.
// Stored at ~/.local/state/veyra/lockscreen_widgets.json with zero idle polling
// or file watchers; edits are debounced and written atomically via write_text.py.
Item {
    id: root

    readonly property string statePath: XdgPaths.stateDir + "/lockscreen_widgets.json"
    readonly property int schemaVersion: 1

    property bool editorOpen: false
    property bool loaded: false
    property var monitorWidgets: ({})
    property int revision: 0
    property int _uidSeq: 0
    property bool writeBlocked: false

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

    function openEditor() {
        if (AppState.screenLocked)
            return;
        AppState.closeAllWidgets();
        root.editorOpen = true;
    }

    function closeEditor() {
        root.editorOpen = false;
    }

    function toggleEditor() {
        if (AppState.screenLocked)
            return;
        if (root.editorOpen)
            closeEditor();
        else
            openEditor();
    }

    function generateUid() {
        _uidSeq += 1;
        return "lw_" + Date.now() + "_" + _uidSeq;
    }

    function isPlainObject(val) {
        return val !== null && typeof val === "object" && !Array.isArray(val);
    }

    function clampScale(val) {
        const num = Number(val);
        if (!Number.isFinite(num))
            return 1.0;
        return Math.round(Math.max(0.5, Math.min(2.0, num)) * 100) / 100;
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
            "x": 64 + step * 36,
            "y": 112 + step * 36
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
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || !Number.isInteger(idx) || idx < 0 || idx >= list.length)
            return false;
        list.splice(idx, 1);
        if (list.length === 0)
            delete nextMap[targetScreen];
        else
            nextMap[targetScreen] = normalizeZIndices(list);
        commitMap(nextMap);
        return true;
    }

    function updateWidgetData(screenName, widgetIndex, patch) {
        const targetScreen = String(screenName || "");
        const idx = Number(widgetIndex);
        if (!isPlainObject(patch))
            return false;
        const nextMap = cloneMap();
        const list = nextMap[targetScreen];
        if (!Array.isArray(list) || !Number.isInteger(idx) || idx < 0 || idx >= list.length)
            return false;
        const entry = list[idx];
        if (patch.x !== undefined && Number.isFinite(Number(patch.x)))
            entry.x = Math.round(Number(patch.x));
        if (patch.y !== undefined && Number.isFinite(Number(patch.y)))
            entry.y = Math.round(Number(patch.y));
        if (patch.scale !== undefined)
            entry.scale = clampScale(patch.scale);
        if (patch.opacity !== undefined)
            entry.opacity = clampOpacity(patch.opacity);
        if (patch.zIndex !== undefined && Number.isFinite(Number(patch.zIndex))) {
            entry.zIndex = Math.round(Number(patch.zIndex));
            normalizeZIndices(list);
        }
        if (isPlainObject(patch.widgetData))
            entry.widgetData = Object.assign({}, entry.widgetData || {}, patch.widgetData);
        commitMap(nextMap);
        return true;
    }

    function bringToFront(screenName, widgetIndex) {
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

    function clearScreen(screenName) {
        const targetScreen = String(screenName || "");
        const nextMap = cloneMap();
        if (!(targetScreen in nextMap))
            return;
        delete nextMap[targetScreen];
        commitMap(nextMap);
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
            console.warn("Veyra LockScreenWidgetRegistry: could not parse lockscreen_widgets.json; keeping it untouched:", err);
            root.writeBlocked = true;
            root.monitorWidgets = ({});
            root.revision += 1;
        }
        root.loaded = true;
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
        id: saverProc

        stdinEnabled: true
    }
}
