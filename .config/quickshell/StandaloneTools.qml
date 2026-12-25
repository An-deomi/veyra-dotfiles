import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services
import qs.Modules.KeybindsCheatSheet
import qs.Modules.Settings

// Single persistent companion Quickshell process hosting standalone utility
// windows (Keybinds Manager + Settings) off the main shell's GUI/EGL thread.
// Both windows load lazily on first open to cut idle RAM, then stay alive hidden
// for instant reopen with 0 ms desktop-widget pause.
ShellRoot {
    id: root

    settings.watchFiles: false

    property bool readyAnnounced: false
    property bool keybindsWarm: false
    property bool settingsWarm: false

    function prepareSettingsOpen(tabIndex, desktopEditMode) {
        SettingsService.reloadFromDisk();
        DesktopWidgetRegistry.reloadFromDisk();
        WallpaperManager.reloadCurrentWallpaper();
        DesktopWidgetRegistry.setEditModeLocal(desktopEditMode);
        AppState.pendingSettingsTab = tabIndex >= 0 ? tabIndex : 0;
    }

    function focusTitle(titleRegex) {
        focusProc.command = ["hyprctl", "dispatch", "focuswindow", "title:" + titleRegex];
        focusProc.startDetached();
    }

    function openKeybinds() {
        if (!root.keybindsWarm)
            root.keybindsWarm = true;
        if (keybindsLoader.item) {
            if (!keybindsLoader.item.isOpen)
                keybindsLoader.item.isOpen = true;
            else
                root.focusTitle("^Veyra Keybinds Manager$");
        }
    }

    function toggleKeybinds() {
        if (!root.keybindsWarm) {
            root.keybindsWarm = true;
            if (keybindsLoader.item)
                keybindsLoader.item.isOpen = true;
            return;
        }
        if (keybindsLoader.item)
            keybindsLoader.item.isOpen = !keybindsLoader.item.isOpen;
    }

    function openSettings(tabIndex, desktopEditMode) {
        if (!root.settingsWarm) {
            root.prepareSettingsOpen(tabIndex, desktopEditMode);
            root.settingsWarm = true;
            if (settingsLoader.item)
                settingsLoader.item.isOpen = true;
            return;
        }
        if (!settingsLoader.item)
            return;
        if (!settingsLoader.item.isOpen) {
            root.prepareSettingsOpen(tabIndex, desktopEditMode);
            settingsLoader.item.isOpen = true;
        } else {
            DesktopWidgetRegistry.setEditModeLocal(desktopEditMode);
            if (tabIndex >= 0)
                settingsLoader.item.activeTab = tabIndex;
            root.focusTitle("^Veyra Settings$");
        }
    }

    function toggleSettings(tabIndex, desktopEditMode) {
        if (!root.settingsWarm) {
            root.openSettings(tabIndex, desktopEditMode);
            return;
        }
        if (!settingsLoader.item)
            return;
        if (settingsLoader.item.isOpen) {
            settingsLoader.item.isOpen = false;
        } else {
            root.prepareSettingsOpen(tabIndex, desktopEditMode);
            settingsLoader.item.isOpen = true;
        }
    }

    function handleReady() {
        if (!SettingsService.settingsLoaded || root.readyAnnounced)
            return;
        root.readyAnnounced = true;
        console.log("VEYRA_TOOLS_READY");

        const initialTool = String(Quickshell.env("VEYRA_INITIAL_TOOL") || "");
        const rawTab = Number(Quickshell.env("VEYRA_SETTINGS_TAB"));
        const initialTab = (Number.isInteger(rawTab) && rawTab >= 0) ? rawTab : 0;
        const initialEdit = String(Quickshell.env("VEYRA_DESKTOP_EDIT") || "") === "1";

        if (initialTool === "veyra_keybinds")
            root.openKeybinds();
        else if (initialTool === "veyra_settings")
            root.openSettings(initialTab, initialEdit);
    }

    Process {
        id: focusProc
    }

    IpcHandler {
        function toggle(widgetId: string, tabIndex: int, desktopEditMode: bool) {
            if (widgetId === "veyra_keybinds")
                root.toggleKeybinds();
            else if (widgetId === "veyra_settings")
                root.toggleSettings(tabIndex, desktopEditMode);
        }

        function open(widgetId: string, tabIndex: int, desktopEditMode: bool) {
            if (widgetId === "veyra_keybinds")
                root.openKeybinds();
            else if (widgetId === "veyra_settings")
                root.openSettings(tabIndex, desktopEditMode);
        }

        function close(widgetId: string) {
            if (widgetId === "veyra_keybinds" && keybindsLoader.item)
                keybindsLoader.item.isOpen = false;
            else if (widgetId === "veyra_settings" && settingsLoader.item)
                settingsLoader.item.isOpen = false;
        }

        target: "tools"
    }

    Connections {
        target: SettingsService

        function onSettingsLoadedChanged() {
            root.handleReady();
        }
    }

    Component.onCompleted: handleReady()

    Loader {
        id: keybindsLoader

        active: root.keybindsWarm

        sourceComponent: Component {
            KeybindsCheatSheet {
                isOpen: false
            }
        }
    }

    Loader {
        id: settingsLoader

        active: root.settingsWarm

        sourceComponent: Component {
            Settings {
                isOpen: false
            }
        }
    }
}
