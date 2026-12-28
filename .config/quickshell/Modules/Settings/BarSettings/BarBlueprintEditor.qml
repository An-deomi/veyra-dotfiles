import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components
import qs.Modules.Settings.BarSettings
import qs.Modules.Settings.Components

// Veyra-native interactive bar layout customizer orchestrator:
//   1. Mode-aware curated layout presets strip
//   2. BarBlueprintPreview (clickable Island pills / Convex notches)
//   3. BarWidgetInspectorTray (chip flow, add picker & inline config panel)
Item {
    id: root

    property string activeSlot: SettingsService.barIslandMode ? "island_left" : "left"
    property string selectedWidgetId: ""
    property bool pickerOpen: false

    readonly property bool isIsland: SettingsService.barIslandMode
    readonly property bool isCenterIsland: isIsland && activeSlot === "island_center"
    readonly property bool isCompactSlot: activeSlot === "island_left" || activeSlot === "island_right"
    readonly property var activeLaneWidgets: {
        switch (root.activeSlot) {
        case "left":
            return SettingsService.barWidgetsLeft || [];
        case "center":
            return SettingsService.barWidgetsCenter || [];
        case "right":
            return SettingsService.barWidgetsRight || [];
        case "island_left":
            return SettingsService.islandLeftWidgets || [];
        case "island_right":
            return SettingsService.islandRightWidgets || [];
        default:
            return [];
        }
    }
    readonly property var catalogWidgets: BarWidgetRegistry.availableWidgets(root.isCompactSlot)
    readonly property var quickIcons: [
        "pixel-sparkles",
        "pixel-folder",
        "pixel-gamepad",
        "pixel-music",
        "pixel-monitor",
        "pixel-settings",
        "pixel-power",
        "pixel-wifi"
    ]

    readonly property var convexPresets: [
        {
            "id": "balanced",
            "label": "Balanced",
            "description": "Workspaces left, clock & media center, recording/CC/tray right.",
            "left": ["workspaces"],
            "center": ["clock", "media"],
            "right": ["recording", "control_center", "tray"]
        },
        {
            "id": "minimal",
            "label": "Minimal",
            "description": "Clean essentials: workspaces, clock, and Control Center.",
            "left": ["workspaces"],
            "center": ["clock"],
            "right": ["control_center"]
        },
        {
            "id": "creator",
            "label": "Creator",
            "description": "Active window title, media, recording, sysmon, CC, and tray.",
            "left": ["workspaces", "active_window"],
            "center": ["clock", "media"],
            "right": ["recording", "sysmon", "control_center", "tray"]
        },
        {
            "id": "compact",
            "label": "Compact",
            "description": "Tight workspace + clock strip with sysmon, CC, and tray.",
            "left": ["workspaces"],
            "center": ["clock"],
            "right": ["sysmon", "control_center", "tray"]
        }
    ]

    readonly property var islandPresets: [
        {
            "id": "balanced",
            "label": "Balanced",
            "description": "Sysmon pill, clock + workspaces center, smart media/WS right.",
            "island_left": ["sysmon"],
            "islandCenterWidget": "clock_workspaces",
            "island_right": ["auto_media"]
        },
        {
            "id": "minimal",
            "label": "Minimal",
            "description": "Workspaces left, clock center, Control Center right.",
            "island_left": ["workspaces"],
            "islandCenterWidget": "clock",
            "island_right": ["control_center"]
        },
        {
            "id": "creator",
            "label": "Creator",
            "description": "Sysmon & recording left, clock + preview center, media & title right.",
            "island_left": ["sysmon", "recording"],
            "islandCenterWidget": "clock_workspaces",
            "island_right": ["media", "active_window"]
        },
        {
            "id": "compact",
            "label": "Compact",
            "description": "Sysmon left, clock center, smart media/WS right.",
            "island_left": ["sysmon"],
            "islandCenterWidget": "clock",
            "island_right": ["auto_media"]
        }
    ]

    readonly property var modePresets: root.isIsland ? root.islandPresets : root.convexPresets
    readonly property string activePresetId: {
        const presets = root.modePresets;
        if (root.isIsland) {
            const curL = root.baseList(SettingsService.islandLeftWidgets);
            const curR = root.baseList(SettingsService.islandRightWidgets);
            const curC = SettingsService.islandCenterWidget;
            for (let i = 0; i < presets.length; i++) {
                const p = presets[i];
                if (root.arraysEqual(curL, p.island_left)
                        && curC === p.islandCenterWidget
                        && root.arraysEqual(curR, p.island_right))
                    return p.id;
            }
        } else {
            const curL = root.baseList(SettingsService.barWidgetsLeft);
            const curC = root.baseList(SettingsService.barWidgetsCenter);
            const curR = root.baseList(SettingsService.barWidgetsRight);
            for (let i = 0; i < presets.length; i++) {
                const p = presets[i];
                if (root.arraysEqual(curL, p.left)
                        && root.arraysEqual(curC, p.center)
                        && root.arraysEqual(curR, p.right))
                    return p.id;
            }
        }
        return "";
    }

    readonly property string slotDisplayTitle: {
        switch (root.activeSlot) {
        case "island_left":
            return "Left Pill";
        case "island_center":
            return "Center Island";
        case "island_right":
            return "Right Pill";
        case "left":
            return "Left Notch";
        case "center":
            return "Center Notch";
        case "right":
            return "Right Notch";
        default:
            return "Slot";
        }
    }

    readonly property string slotDescription: {
        switch (root.activeSlot) {
        case "island_left":
            return "Compact widgets inside the left Island capsule.";
        case "island_center":
            return "Idle display for the Center Island capsule.";
        case "island_right":
            return "Compact widgets inside the right Island capsule.";
        case "left":
            return "Widgets after the Veyra logo on the left notch.";
        case "center":
            return "Widgets inside the center notch (auto-divided).";
        case "right":
            return "Widgets in the right status capsule (before the bell).";
        default:
            return "";
        }
    }

    function baseList(list) {
        const arr = Array.isArray(list) ? list : [];
        const out = [];
        for (let i = 0; i < arr.length; i++)
            out.push(BarWidgetRegistry.baseType(arr[i]));
        return out;
    }

    function arraysEqual(a, b) {
        if (!Array.isArray(a) || !Array.isArray(b) || a.length !== b.length)
            return false;
        for (let i = 0; i < a.length; i++) {
            if (a[i] !== b[i])
                return false;
        }
        return true;
    }

    function selectSlot(slotId) {
        if (root.activeSlot === slotId)
            return;
        root.activeSlot = slotId;
        root.selectedWidgetId = "";
        root.pickerOpen = false;
    }

    function applyPreset(preset) {
        if (!preset)
            return;
        if (root.isIsland) {
            SettingsService.setLaneWidgets("island_left", preset.island_left);
            SettingsService.setLaneWidgets("island_right", preset.island_right);
            SettingsService.islandCenterWidget = preset.islandCenterWidget;
        } else {
            SettingsService.setLaneWidgets("left", preset.left);
            SettingsService.setLaneWidgets("center", preset.center);
            SettingsService.setLaneWidgets("right", preset.right);
        }
        root.selectedWidgetId = "";
        root.pickerOpen = false;
    }

    function resetToDefault() {
        if (root.isIsland) {
            SettingsService.resetLaneWidgets("island_left");
            SettingsService.resetLaneWidgets("island_right");
            SettingsService.islandCenterWidget = "clock_workspaces";
        } else {
            SettingsService.resetLaneWidgets("left");
            SettingsService.resetLaneWidgets("center");
            SettingsService.resetLaneWidgets("right");
        }
        root.selectedWidgetId = "";
        root.pickerOpen = false;
    }

    function selectFromDeepLink(instanceId, laneId) {
        const inst = String(instanceId || "").trim();
        let resolvedLane = String(laneId || "").trim();
        if (resolvedLane === "" && inst !== "")
            resolvedLane = SettingsService.findLaneForWidget(inst);

        let targetSlot = root.isIsland ? "island_left" : "left";
        if (root.isIsland) {
            if (resolvedLane === "island_right" || resolvedLane === "right")
                targetSlot = "island_right";
            else if (resolvedLane === "island_center" || resolvedLane === "center")
                targetSlot = "island_center";
            else
                targetSlot = "island_left";
        } else {
            if (resolvedLane === "right" || resolvedLane === "island_right")
                targetSlot = "right";
            else if (resolvedLane === "center" || resolvedLane === "island_center")
                targetSlot = "center";
            else
                targetSlot = "left";
        }

        root.activeSlot = targetSlot;
        root.pickerOpen = false;
        if (targetSlot !== "island_center" && inst !== "" && root.activeLaneWidgets.indexOf(inst) !== -1)
            root.selectedWidgetId = inst;
        else
            root.selectedWidgetId = "";
    }

    Connections {
        target: SettingsService

        function onBarStyleChanged() {
            const cur = root.activeSlot;
            if (SettingsService.barIslandMode) {
                if (cur === "right")
                    root.activeSlot = "island_right";
                else if (cur === "center")
                    root.activeSlot = "island_center";
                else if (cur !== "island_left" && cur !== "island_center" && cur !== "island_right")
                    root.activeSlot = "island_left";
            } else {
                if (cur === "island_right")
                    root.activeSlot = "right";
                else if (cur === "island_center")
                    root.activeSlot = "center";
                else if (cur !== "left" && cur !== "center" && cur !== "right")
                    root.activeSlot = "left";
            }
            root.selectedWidgetId = "";
            root.pickerOpen = false;
        }
    }

    Layout.fillWidth: true
    Layout.preferredHeight: mainCol.implicitHeight
    implicitWidth: 480
    implicitHeight: mainCol.implicitHeight

    ColumnLayout {
        id: mainCol

        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Tokens.spaceMd

        // ── 1. Curated Layout Presets Strip ─────────────────────────────────
        RowLayout {
            Layout.fillWidth: true
            spacing: Tokens.spaceSm

            ThemedText {
                text: "PRESETS"
                customSize: 10
                font.weight: Font.Bold
                color: Tokens.textMuted
            }

            Flow {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Repeater {
                    model: root.modePresets

                    delegate: Rectangle {
                        id: presetChip

                        required property var modelData
                        readonly property bool isActive: root.activePresetId === modelData.id

                        implicitWidth: presetLabel.implicitWidth + Tokens.spaceMd * 2
                        implicitHeight: 28
                        radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                        antialiasing: !Tokens.pixelMode
                        color: presetChip.isActive
                            ? Tokens.surfaceAccentWarm
                            : (presetMouse.containsMouse ? Tokens.surface2 : Tokens.surface0)
                        border.width: presetChip.isActive ? Tokens.outlineWidth : 1
                        border.color: presetChip.isActive
                            ? Tokens.outlineActive
                            : (presetMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                        ThemedText {
                            id: presetLabel

                            anchors.centerIn: parent
                            text: presetChip.modelData.label
                            customSize: Constants.sizeXs + 1
                            font.weight: presetChip.isActive ? Font.Bold : Font.DemiBold
                            color: presetChip.isActive ? Tokens.accent : Tokens.textPrimary
                        }

                        MouseArea {
                            id: presetMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyPreset(presetChip.modelData)
                        }

                        ThemedTooltip {
                            visible: presetMouse.containsMouse && String(presetChip.modelData.description || "") !== ""
                            text: String(presetChip.modelData.description || "")
                        }
                    }
                }

                Rectangle {
                    visible: root.activePresetId === ""
                    implicitWidth: customLabel.implicitWidth + Tokens.spaceMd
                    implicitHeight: 28
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.outlineSubtle

                    ThemedText {
                        id: customLabel

                        anchors.centerIn: parent
                        text: "Custom"
                        customSize: Constants.sizeXs + 1
                        font.weight: Font.DemiBold
                        color: Tokens.textMuted
                    }
                }
            }

            VeyraButton {
                text: "Reset"
                variant: "ghost"
                implicitHeight: 28
                onClicked: root.resetToDefault()
            }
        }

        // ── 2. Interactive Live Mini-Bar Blueprint ──────────────────────────
        BarBlueprintPreview {
            activeSlot: root.activeSlot
            isIsland: root.isIsland
            selectedWidgetId: root.selectedWidgetId
            onSlotSelected: (slotId) => root.selectSlot(slotId)
        }

        // ── 3. Single Focused Inspector Tray ────────────────────────────────
        BarWidgetInspectorTray {
            activeSlot: root.activeSlot
            selectedWidgetId: root.selectedWidgetId
            pickerOpen: root.pickerOpen
            isCenterIsland: root.isCenterIsland
            isCompactSlot: root.isCompactSlot
            slotDisplayTitle: root.slotDisplayTitle
            slotDescription: root.slotDescription
            activeLaneWidgets: root.activeLaneWidgets
            catalogWidgets: root.catalogWidgets
            quickIcons: root.quickIcons
            onWidgetSelected: (instanceId) => root.selectedWidgetId = instanceId
            onPickerToggled: (open) => root.pickerOpen = open
        }
    }
}
