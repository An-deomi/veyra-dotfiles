import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Clipboard
import qs.Modules.Emoji
import qs.Modules.Launcher
import qs.Modules.LockScreen
import qs.Modules.WallpaperSelector

Item {
    id: root

    // Pass the one live notification service instance to the Settings window.
    property var notificationService: null

    // Bar & media sockets — hosted by the active bar style overlay
    // (IslandBar / ConvexDesktop / GamingOverlay), never by standalone windows.

    // Application & drawer widgets
    WidgetLoader {
        widgetId: "launcher"
        asynchronous: true

        sourceComponent: Component {
            Launcher {
            }

        }

    }

    WidgetLoader {
        widgetId: "clipboard"
        asynchronous: true

        sourceComponent: Component {
            Clipboard {
            }

        }

    }

    WidgetLoader {
        widgetId: "wallpaper"
        asynchronous: true

        sourceComponent: Component {
            WallpaperSelector {
            }

        }

    }

    WidgetLoader {
        widgetId: "emoji"
        asynchronous: true

        sourceComponent: Component {
            EmojiPicker {
            }

        }

    }

    // Standalone application windows hosted in one pre-warmed companion qs process
    // so opening/closing Settings or Keybinds never blocks desktop widgets.
    property bool toolsReady: false
    property var pendingToolAction: null

    function handleToolsLogLine(line) {
        if (!line || line.indexOf("VEYRA_TOOLS_READY") === -1)
            return;
        root.toolsReady = true;
        if (root.pendingToolAction) {
            const act = root.pendingToolAction;
            root.pendingToolAction = null;
            root.sendToolsIpc(act.mode, act.widgetId, act.tab, act.edit);
        }
    }

    function sendToolsIpc(mode, widgetId, tab, editMode) {
        toolsIpcProc.command = [
            "qs", "-p", Quickshell.shellDir + "/StandaloneTools.qml",
            "ipc", "call", "tools", mode,
            widgetId,
            String(tab),
            editMode ? "true" : "false"
        ];
        toolsIpcProc.startDetached();
    }

    function startToolsProcess(initialTool, tabIndex) {
        if (toolsProc.running)
            return;
        root.toolsReady = false;
        toolsProc.command = [
            "env",
            "VEYRA_STANDALONE_WINDOW=1",
            "VEYRA_INITIAL_TOOL=" + String(initialTool || ""),
            "VEYRA_SETTINGS_TAB=" + String(tabIndex >= 0 ? tabIndex : 0),
            "VEYRA_DESKTOP_EDIT=" + (DesktopWidgetRegistry.editMode ? "1" : "0"),
            "qs", "-p", Quickshell.shellDir + "/StandaloneTools.qml"
        ];
        toolsProc.running = true;
    }

    function dispatchTool(mode, widgetId) {
        const isSettings = widgetId === "veyra_settings";
        const tab = isSettings ? AppState.pendingSettingsTab : -1;
        if (isSettings)
            AppState.pendingSettingsTab = -1;
        const editNow = DesktopWidgetRegistry.editMode;

        if (!toolsProc.running) {
            root.pendingToolAction = null;
            root.startToolsProcess(widgetId, tab);
            return;
        }
        if (!root.toolsReady) {
            root.pendingToolAction = {
                "mode": mode,
                "widgetId": widgetId,
                "tab": tab,
                "edit": editNow
            };
            return;
        }
        root.sendToolsIpc(mode, widgetId, tab, editNow);
    }

    Timer {
        id: toolsPrewarmTimer

        interval: 4000
        repeat: false
        running: SettingsService.settingsLoaded && !toolsProc.running
        onTriggered: root.startToolsProcess("", -1)
    }

    Process {
        id: toolsProc

        onExited: {
            root.toolsReady = false;
            root.pendingToolAction = null;
        }

        stdout: SplitParser {
            onRead: (data) => root.handleToolsLogLine(data)
        }

        stderr: SplitParser {
            onRead: (data) => root.handleToolsLogLine(data)
        }
    }

    Process {
        id: toolsIpcProc
    }

    Connections {
        target: AppState

        function onToggleWidget(id) {
            if (id === "veyra_keybinds" || id === "veyra_settings")
                root.dispatchTool("toggle", id);
        }

        function onOpenWidget(id) {
            if (id === "veyra_keybinds" || id === "veyra_settings")
                root.dispatchTool("open", id);
        }
    }

    LockScreen {
        id: lockScreen
    }

}
