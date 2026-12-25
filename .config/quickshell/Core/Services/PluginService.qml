pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core

// Lightweight metadata registry for drop-in community extensions under
// ~/.local/share/veyra/ (wings, desktop widgets, app templates, themes).
// Performs no QML instantiation and incurs zero idle RAM/VRAM overhead when empty.
Item {
    id: root

    readonly property string extensionsRoot: XdgPaths.dataDir
    property var wings: []
    property var desktopWidgets: []
    property var templates: []
    property var themes: []
    property var scanErrors: []
    property bool loaded: false
    property bool _syncAfterScan: false
    readonly property bool scanning: scanProc.running
    readonly property int totalCount: wings.length + desktopWidgets.length + templates.length + themes.length
    readonly property bool hasExtensions: totalCount > 0
    readonly property bool hasDesktopWidgets: desktopWidgets.length > 0

    signal reloaded()

    function refresh() {
        if (scanProc.running)
            return;
        if (XdgPaths.standaloneWindowMode && root.loaded)
            root._syncAfterScan = true;
        scanProc.running = true;
    }

    function reload() {
        refresh();
    }

    function findDesktopWidget(pluginId) {
        return findById("desktop", pluginId);
    }

    function wingsForSide(side) {
        const target = String(side || "").toLowerCase();
        const result = [];
        for (let i = 0; i < wings.length; i++) {
            const w = wings[i];
            if (w && String(w.defaultSide || "right").toLowerCase() === target)
                result.push(w);
        }
        return result;
    }

    function findById(kind, pluginId) {
        const idStr = String(pluginId || "");
        let list = [];
        if (kind === "wing" || kind === "wings")
            list = wings;
        else if (kind === "desktop" || kind === "desktopWidgets")
            list = desktopWidgets;
        else if (kind === "template" || kind === "templates")
            list = templates;
        else if (kind === "theme" || kind === "themes")
            list = themes;
        for (let i = 0; i < list.length; i++) {
            if (list[i] && list[i].id === idStr)
                return list[i];
        }
        return null;
    }

    Process {
        id: scanProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/scan_plugins.py", "--data-dir", root.extensionsRoot]
        stdout: StdioCollector { id: scanOutput }
        stderr: StdioCollector { id: scanError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse(scanOutput.text || "{}");
                    root.wings = Array.isArray(parsed.wings) ? parsed.wings : [];
                    root.desktopWidgets = Array.isArray(parsed.desktop) ? parsed.desktop : [];
                    root.templates = Array.isArray(parsed.templates) ? parsed.templates : [];
                    root.themes = Array.isArray(parsed.themes) ? parsed.themes : [];
                    root.scanErrors = Array.isArray(parsed.errors) ? parsed.errors : [];
                } catch (err) {
                    root.scanErrors = ["Could not parse plugin scan output: " + err];
                }
            } else {
                const msg = scanError.text.trim();
                root.scanErrors = [msg || ("scan_plugins.py exited with " + exitCode)];
            }
            root.loaded = true;
            root.reloaded();
            if (root._syncAfterScan) {
                root._syncAfterScan = false;
                if (exitCode === 0)
                    syncPluginsProc.startDetached();
            }
        }
    }

    Process {
        id: syncPluginsProc

        command: ["qs", "-p", Quickshell.shellDir, "ipc", "call", "veyraSync", "reloadPlugins"]
    }

    Component.onCompleted: refresh()
}
