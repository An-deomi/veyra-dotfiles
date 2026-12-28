pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.Core.Services

// Metadata registry, action runner, and Settings deep-link helper for bar widgets.
QtObject {
    id: registry

    readonly property var widgets: [
        {
            "id": "workspaces",
            "label": "Workspaces",
            "description": "Hyprland workspace indicators and wheel switching.",
            "icon": "pixel-layers",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": false,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "clock",
            "label": "Clock",
            "description": "Current time and date readout; click opens Calendar.",
            "icon": "pixel-timer",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": false,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "media",
            "label": "Media",
            "description": "Now-playing track info or compact album art.",
            "icon": "pixel-music",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "auto_media",
            "label": "Smart Media / WS",
            "description": "Shows album art when media plays, active workspace when idle.",
            "icon": "pixel-music",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "sysmon",
            "label": "System Monitor",
            "description": "Live network download readout; click opens system monitor.",
            "icon": "pixel-cpu",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": false,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "active_window",
            "label": "Active Window",
            "description": "Focused application icon and truncated window title.",
            "icon": "pixel-window",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": true,
                "scale": 1.0,
                "maxWidth": 180,
                "fallbackText": "Desktop",
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "tray",
            "label": "System Tray",
            "description": "Background app status icons and tray menus.",
            "icon": "pixel-apps",
            "compactCompatible": false,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": false,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "control_center",
            "label": "Control Center",
            "description": "Quick toggle button for the Control Center panel.",
            "icon": "pixel-sliders",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": false,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "recording",
            "label": "Recording Badge",
            "description": "Live elapsed timer and pause/stop controls while recording.",
            "icon": "pixel-video",
            "compactCompatible": true,
            "allowMultiple": false,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": true,
                "scale": 1.0,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "spacer",
            "label": "Spacer",
            "description": "Configurable transparent horizontal gap between widgets.",
            "icon": "pixel-bar",
            "compactCompatible": true,
            "allowMultiple": true,
            "defaultConfig": {
                "showIcon": false,
                "showLabel": false,
                "scale": 1.0,
                "width": 16,
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        },
        {
            "id": "custom_button",
            "label": "Custom Button",
            "description": "Custom icon/label button with shell, IPC, or widget actions.",
            "icon": "pixel-sparkles",
            "compactCompatible": true,
            "allowMultiple": true,
            "defaultConfig": {
                "showIcon": true,
                "showLabel": true,
                "scale": 1.0,
                "icon": "pixel-sparkles",
                "label": "Action",
                "tooltip": "",
                "onClickAction": "",
                "onMiddleClickAction": "",
                "onScrollUpAction": "",
                "onScrollDownAction": ""
            }
        }
    ]

    function baseType(instanceId) {
        return String(instanceId || "").split("#")[0].trim();
    }

    function metaFor(instanceIdOrType) {
        const base = baseType(instanceIdOrType);
        for (let i = 0; i < widgets.length; i++) {
            if (widgets[i].id === base)
                return widgets[i];
        }
        return null;
    }

    function defaultConfigFor(instanceIdOrType) {
        const meta = metaFor(instanceIdOrType);
        if (meta && meta.defaultConfig)
            return Object.assign({}, meta.defaultConfig);
        return {
            "showIcon": true,
            "showLabel": true,
            "scale": 1.0,
            "onClickAction": "",
            "onMiddleClickAction": "",
            "onScrollUpAction": "",
            "onScrollDownAction": ""
        };
    }

    function resolvedConfig(instanceId, allConfigs) {
        const merged = defaultConfigFor(instanceId);
        if (allConfigs && typeof allConfigs === "object" && !Array.isArray(allConfigs)) {
            const override = allConfigs[instanceId];
            if (override && typeof override === "object" && !Array.isArray(override)) {
                const keys = Object.keys(override);
                for (let i = 0; i < keys.length; i++)
                    merged[keys[i]] = override[keys[i]];
            }
        }
        return merged;
    }

    function displayName(instanceId, allConfigs) {
        const rawId = String(instanceId || "").trim();
        const base = baseType(rawId);
        const meta = metaFor(base);
        let label = meta ? meta.label : rawId;
        if (base === "custom_button") {
            const cfg = resolvedConfig(rawId, allConfigs);
            const customLabel = String(cfg.label || "").trim();
            if (customLabel !== "")
                label = customLabel;
        }
        const hashIdx = rawId.indexOf("#");
        if (hashIdx !== -1) {
            const suffix = rawId.slice(hashIdx + 1).trim();
            if (suffix !== "")
                label += " #" + suffix;
        }
        return label;
    }

    function availableWidgets(compactOnly) {
        if (!compactOnly)
            return widgets;
        const filtered = [];
        for (let i = 0; i < widgets.length; i++) {
            if (widgets[i].compactCompatible)
                filtered.push(widgets[i]);
        }
        return filtered;
    }

    function executeAction(actionStr) {
        const cmd = String(actionStr || "").trim();
        if (cmd === "")
            return false;

        if (cmd.indexOf("widget:") === 0) {
            const target = cmd.slice(7).trim();
            if (target !== "")
                AppState.toggleWidget(target);
            return target !== "";
        }

        if (cmd.indexOf("ipc:") === 0) {
            const body = cmd.slice(4).trim();
            const parts = body.split(/\s+/).filter((s) => s.length > 0);
            if (parts.length >= 2) {
                Quickshell.execDetached(["qs", "ipc", "call"].concat(parts));
                return true;
            }
            return false;
        }

        if (cmd.indexOf("hypr:") === 0) {
            const hyprCmd = cmd.slice(5).trim();
            if (hyprCmd !== "") {
                Hyprland.dispatch(hyprCmd);
                return true;
            }
            return false;
        }

        Quickshell.execDetached(["sh", "-c", cmd]);
        return true;
    }

    function openWidgetConfig(instanceId, laneId) {
        const id = String(instanceId || "").trim();
        if (id === "")
            return;
        const resolvedLane = (laneId !== undefined && laneId !== null && String(laneId).trim() !== "")
            ? String(laneId).trim()
            : SettingsService.findLaneForWidget(id);
        AppState.pendingSettingsTab = 1;
        AppState.pendingSettingSubTab = "style";
        AppState.pendingBarWidgetLane = resolvedLane;
        AppState.pendingBarWidgetId = id;
        AppState.openWidget("veyra_settings");
    }
}
