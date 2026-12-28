import QtQuick
import QtQuick.Layouts
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Bar.Components
import qs.Modules.Settings.Components

// Veyra-native interactive bar layout customizer:
//   1. Mode-aware curated layout presets strip
//   2. Live clickable mini-bar blueprint (Island pills / Convex notches)
//   3. Single focused inspector tray with chip flow, add picker & inline config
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
    readonly property bool hasValidSelection: !root.isCenterIsland
        && root.selectedWidgetId !== ""
        && root.activeLaneWidgets.indexOf(root.selectedWidgetId) !== -1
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

    function iconForInstance(instanceId) {
        const base = BarWidgetRegistry.baseType(instanceId);
        const cfg = BarWidgetRegistry.resolvedConfig(instanceId, SettingsService.barWidgetConfigs);
        if (base === "custom_button" && String(cfg.icon || "").trim() !== "")
            return String(cfg.icon).trim();
        const meta = BarWidgetRegistry.metaFor(base);
        return meta ? meta.icon : "pixel-apps";
    }

    function shortLabelForInstance(instanceId) {
        const base = BarWidgetRegistry.baseType(instanceId);
        if (base === "control_center")
            return "CC";
        if (base === "active_window")
            return "Title";
        if (base === "auto_media")
            return "Auto";
        if (base === "workspaces")
            return "WS";
        if (base === "recording")
            return "Rec";
        if (base === "sysmon")
            return "Net";
        if (base === "spacer")
            return "Gap";
        return BarWidgetRegistry.displayName(instanceId, SettingsService.barWidgetConfigs);
    }

    function isBaseTypeInLane(baseId) {
        const list = root.activeLaneWidgets;
        for (let i = 0; i < list.length; i++) {
            if (BarWidgetRegistry.baseType(list[i]) === baseId)
                return true;
        }
        return false;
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
        Rectangle {
            id: blueprintCanvas

            Layout.fillWidth: true
            Layout.preferredHeight: 112
            implicitHeight: 112
            radius: Tokens.pixelMode ? 0 : Tokens.radiusLg
            antialiasing: !Tokens.pixelMode
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle
            clip: true

            // Subtle desktop window hints at the bottom for spatial context
            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                opacity: 0.3

                Rectangle {
                    width: 120
                    height: 18
                    radius: Tokens.pixelMode ? 0 : 4
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.outlineSubtle
                }

                Rectangle {
                    width: 84
                    height: 18
                    radius: Tokens.pixelMode ? 0 : 4
                    color: Tokens.surface2
                    border.width: 1
                    border.color: Tokens.outlineSubtle
                }
            }

            // Island Mode: 3 clickable capsules
            RowLayout {
                id: islandBlueprintRow

                visible: root.isIsland
                anchors.top: parent.top
                anchors.topMargin: SettingsService.islandAttachment === "attached" ? 0 : 14
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Tokens.spaceLg
                anchors.rightMargin: Tokens.spaceLg
                spacing: Math.max(8, Math.min(20, SettingsService.islandGap))

                // Left Pill
                Item {
                    readonly property bool selected: root.activeSlot === "island_left"

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 62

                    Rectangle {
                        id: ilShadow

                        visible: parent.selected
                        x: Tokens.pixelMode ? 2 : 0
                        y: 3
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        antialiasing: !Tokens.pixelMode
                        color: parent.selected ? Tokens.surfaceAccentWarm : (ilMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: parent.selected
                            ? Tokens.outlineActive
                            : (ilMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Repeater {
                                model: (SettingsService.islandLeftWidgets || []).slice(0, 4)

                                delegate: Row {
                                    required property string modelData
                                    spacing: 3

                                    SvgIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        icon: root.iconForInstance(parent.modelData)
                                        iconSize: 12
                                        iconColor: root.activeSlot === "island_left" ? Tokens.accent : Tokens.textPrimary
                                        flat: true
                                    }

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.shortLabelForInstance(parent.modelData)
                                        customSize: 10
                                        font.weight: Font.DemiBold
                                        color: Tokens.textPrimary
                                    }
                                }
                            }

                            ThemedText {
                                visible: (SettingsService.islandLeftWidgets || []).length === 0
                                text: "Empty"
                                customSize: 10
                                color: Tokens.textMuted
                            }
                        }

                        MouseArea {
                            id: ilMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectSlot("island_left")
                        }
                    }

                    ThemedText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 44
                        text: "LEFT PILL"
                        customSize: 9
                        font.weight: Font.Bold
                        color: parent.selected ? Tokens.accent : Tokens.textMuted
                    }
                }

                // Center Island
                Item {
                    readonly property bool selected: root.activeSlot === "island_center"

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1.45
                    Layout.preferredHeight: 62

                    Rectangle {
                        visible: parent.selected
                        x: Tokens.pixelMode ? 2 : 0
                        y: 3
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        antialiasing: !Tokens.pixelMode
                        color: parent.selected ? Tokens.surfaceAccentWarm : (icMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: parent.selected
                            ? Tokens.outlineActive
                            : (icMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            SvgIcon {
                                visible: SettingsService.islandCenterWidget !== "workspaces"
                                anchors.verticalCenter: parent.verticalCenter
                                icon: "pixel-timer"
                                iconSize: 12
                                iconColor: root.activeSlot === "island_center" ? Tokens.accent : Tokens.textPrimary
                                flat: true
                            }

                            ThemedText {
                                visible: SettingsService.islandCenterWidget !== "workspaces"
                                anchors.verticalCenter: parent.verticalCenter
                                text: "12:34"
                                customSize: 10
                                font.family: Tokens.displayFontFamily
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                            }

                            Rectangle {
                                visible: SettingsService.islandCenterWidget === "clock_workspaces"
                                anchors.verticalCenter: parent.verticalCenter
                                width: 1
                                height: 12
                                color: Tokens.outlineStrong
                            }

                            Row {
                                visible: SettingsService.islandCenterWidget !== "clock"
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 3

                                Rectangle {
                                    width: 10
                                    height: 5
                                    radius: Tokens.pixelMode ? 0 : 2.5
                                    color: Tokens.accent
                                }

                                Rectangle {
                                    width: 5
                                    height: 5
                                    radius: Tokens.pixelMode ? 0 : 2.5
                                    color: Tokens.textMuted
                                }

                                Rectangle {
                                    width: 5
                                    height: 5
                                    radius: Tokens.pixelMode ? 0 : 2.5
                                    color: Tokens.textMuted
                                }
                            }
                        }

                        MouseArea {
                            id: icMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectSlot("island_center")
                        }
                    }

                    ThemedText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 44
                        text: "CENTER ISLAND"
                        customSize: 9
                        font.weight: Font.Bold
                        color: parent.selected ? Tokens.accent : Tokens.textMuted
                    }
                }

                // Right Pill
                Item {
                    readonly property bool selected: root.activeSlot === "island_right"

                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    Layout.preferredHeight: 62

                    Rectangle {
                        visible: parent.selected
                        x: Tokens.pixelMode ? 2 : 0
                        y: 3
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        color: Tokens.hardShadowColor
                    }

                    Rectangle {
                        width: parent.width
                        height: 36
                        radius: Tokens.pixelMode ? 0 : 18
                        antialiasing: !Tokens.pixelMode
                        color: parent.selected ? Tokens.surfaceAccentWarm : (irMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                        border.width: Tokens.outlineWidth
                        border.color: parent.selected
                            ? Tokens.outlineActive
                            : (irMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                        Row {
                            anchors.centerIn: parent
                            spacing: 6

                            Repeater {
                                model: (SettingsService.islandRightWidgets || []).slice(0, 4)

                                delegate: Row {
                                    required property string modelData
                                    spacing: 3

                                    SvgIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        icon: root.iconForInstance(parent.modelData)
                                        iconSize: 12
                                        iconColor: root.activeSlot === "island_right" ? Tokens.accent : Tokens.textPrimary
                                        flat: true
                                    }

                                    ThemedText {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: root.shortLabelForInstance(parent.modelData)
                                        customSize: 10
                                        font.weight: Font.DemiBold
                                        color: Tokens.textPrimary
                                    }
                                }
                            }

                            ThemedText {
                                visible: (SettingsService.islandRightWidgets || []).length === 0
                                text: "Empty"
                                customSize: 10
                                color: Tokens.textMuted
                            }
                        }

                        MouseArea {
                            id: irMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.selectSlot("island_right")
                        }
                    }

                    ThemedText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 44
                        text: "RIGHT PILL"
                        customSize: 9
                        font.weight: Font.Bold
                        color: parent.selected ? Tokens.accent : Tokens.textMuted
                    }
                }
            }

            // Convex Mode: 3 sculpted top notches connected by a thin top bezel strip
            Item {
                visible: !root.isIsland
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                height: 76

                // Thin top bezel bar
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: 8
                    color: Tokens.surface2
                }

                Rectangle {
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    anchors.left: parent.left
                    anchors.right: parent.right
                    height: Tokens.pixelMode ? 2 : 1
                    color: Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle
                }

                RowLayout {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: Tokens.spaceMd
                    anchors.rightMargin: Tokens.spaceMd
                    spacing: Tokens.spaceLg

                    // Left Notch
                    Item {
                        readonly property bool selected: root.activeSlot === "left"

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.05
                        Layout.preferredHeight: 62

                        Rectangle {
                            visible: parent.selected
                            x: Tokens.pixelMode ? 2 : 0
                            y: 3
                            width: parent.width
                            height: 36
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            width: parent.width
                            height: 36
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            antialiasing: !Tokens.pixelMode
                            color: parent.selected ? Tokens.surfaceAccentWarm : (clMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: parent.selected
                                ? Tokens.outlineActive
                                : (clMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                            // Flatten top edge into the bezel bar without erasing side borders
                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: parent.border.width
                                anchors.rightMargin: parent.border.width
                                height: 10
                                color: parent.color
                            }

                            Row {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 2
                                spacing: 6

                                Repeater {
                                    model: (SettingsService.barWidgetsLeft || []).slice(0, 4)

                                    delegate: Row {
                                        required property string modelData
                                        spacing: 3

                                        SvgIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            icon: root.iconForInstance(parent.modelData)
                                            iconSize: 12
                                            iconColor: root.activeSlot === "left" ? Tokens.accent : Tokens.textPrimary
                                            flat: true
                                        }

                                        ThemedText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.shortLabelForInstance(parent.modelData)
                                            customSize: 10
                                            font.weight: Font.DemiBold
                                            color: Tokens.textPrimary
                                        }
                                    }
                                }

                                ThemedText {
                                    visible: (SettingsService.barWidgetsLeft || []).length === 0
                                    text: "Empty"
                                    customSize: 10
                                    color: Tokens.textMuted
                                }
                            }

                            MouseArea {
                                id: clMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectSlot("left")
                            }
                        }

                        ThemedText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 44
                            text: "LEFT NOTCH"
                            customSize: 9
                            font.weight: Font.Bold
                            color: parent.selected ? Tokens.accent : Tokens.textMuted
                        }
                    }

                    // Center Notch
                    Item {
                        readonly property bool selected: root.activeSlot === "center"

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.25
                        Layout.preferredHeight: 68

                        Rectangle {
                            visible: parent.selected
                            x: Tokens.pixelMode ? 2 : 0
                            y: 3
                            width: parent.width
                            height: 40
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            width: parent.width
                            height: 40
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            antialiasing: !Tokens.pixelMode
                            color: parent.selected ? Tokens.surfaceAccentWarm : (ccMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: parent.selected
                                ? Tokens.outlineActive
                                : (ccMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: parent.border.width
                                anchors.rightMargin: parent.border.width
                                height: 10
                                color: parent.color
                            }

                            Row {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 2
                                spacing: 6

                                Repeater {
                                    model: (SettingsService.barWidgetsCenter || []).slice(0, 4)

                                    delegate: Row {
                                        required property string modelData
                                        required property int index
                                        spacing: 6

                                        Rectangle {
                                            visible: index > 0
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: 1
                                            height: 12
                                            color: Tokens.outlineStrong
                                        }

                                        Row {
                                            spacing: 3

                                            SvgIcon {
                                                anchors.verticalCenter: parent.verticalCenter
                                                icon: root.iconForInstance(parent.parent.modelData)
                                                iconSize: 12
                                                iconColor: root.activeSlot === "center" ? Tokens.accent : Tokens.textPrimary
                                                flat: true
                                            }

                                            ThemedText {
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: root.shortLabelForInstance(parent.parent.modelData)
                                                customSize: 10
                                                font.weight: Font.DemiBold
                                                color: Tokens.textPrimary
                                            }
                                        }
                                    }
                                }

                                ThemedText {
                                    visible: (SettingsService.barWidgetsCenter || []).length === 0
                                    text: "Empty"
                                    customSize: 10
                                    color: Tokens.textMuted
                                }
                            }

                            MouseArea {
                                id: ccMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectSlot("center")
                            }
                        }

                        ThemedText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 48
                            text: "CENTER NOTCH"
                            customSize: 9
                            font.weight: Font.Bold
                            color: parent.selected ? Tokens.accent : Tokens.textMuted
                        }
                    }

                    // Right Notch
                    Item {
                        readonly property bool selected: root.activeSlot === "right"

                        Layout.fillWidth: true
                        Layout.preferredWidth: 1.05
                        Layout.preferredHeight: 62

                        Rectangle {
                            visible: parent.selected
                            x: Tokens.pixelMode ? 2 : 0
                            y: 3
                            width: parent.width
                            height: 36
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            width: parent.width
                            height: 36
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
                            antialiasing: !Tokens.pixelMode
                            color: parent.selected ? Tokens.surfaceAccentWarm : (crMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                            border.width: Tokens.outlineWidth
                            border.color: parent.selected
                                ? Tokens.outlineActive
                                : (crMouse.containsMouse ? Tokens.outlineStrong : (Tokens.pixelMode ? Theme.accent : Tokens.outlineSubtle))

                            Rectangle {
                                anchors.top: parent.top
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: parent.border.width
                                anchors.rightMargin: parent.border.width
                                height: 10
                                color: parent.color
                            }

                            Row {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: 2
                                spacing: 6

                                Repeater {
                                    model: (SettingsService.barWidgetsRight || []).slice(0, 4)

                                    delegate: Row {
                                        required property string modelData
                                        spacing: 3

                                        SvgIcon {
                                            anchors.verticalCenter: parent.verticalCenter
                                            icon: root.iconForInstance(parent.modelData)
                                            iconSize: 12
                                            iconColor: root.activeSlot === "right" ? Tokens.accent : Tokens.textPrimary
                                            flat: true
                                        }

                                        ThemedText {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: root.shortLabelForInstance(parent.modelData)
                                            customSize: 10
                                            font.weight: Font.DemiBold
                                            color: Tokens.textPrimary
                                        }
                                    }
                                }

                                ThemedText {
                                    visible: (SettingsService.barWidgetsRight || []).length === 0
                                    text: "Empty"
                                    customSize: 10
                                    color: Tokens.textMuted
                                }
                            }

                            MouseArea {
                                id: crMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectSlot("right")
                            }
                        }

                        ThemedText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 44
                            text: "RIGHT NOTCH"
                            customSize: 9
                            font.weight: Font.Bold
                            color: parent.selected ? Tokens.accent : Tokens.textMuted
                        }
                    }
                }
            }
        }

        // ── 3. Single Focused Inspector Tray ────────────────────────────────
        Rectangle {
            id: inspectorTray

            Layout.fillWidth: true
            Layout.preferredHeight: trayCol.implicitHeight + Tokens.spaceMd * 2
            implicitHeight: trayCol.implicitHeight + Tokens.spaceMd * 2
            radius: Tokens.pixelMode ? 0 : Tokens.radiusMd
            antialiasing: !Tokens.pixelMode
            color: Tokens.surface0
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineStrong

            ColumnLayout {
                id: trayCol

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Tokens.spaceMd
                spacing: Tokens.spaceSm

                // Inspector Header
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceSm

                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        spacing: 1

                        RowLayout {
                            spacing: Tokens.spaceXs

                            ThemedText {
                                text: root.slotDisplayTitle
                                customSize: Constants.sizeSm + 1
                                font.family: Tokens.displayFontFamily
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                            }

                            Rectangle {
                                radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                                color: root.isCenterIsland ? Tokens.surfaceAccentWarm : Tokens.surface2
                                border.width: 1
                                border.color: root.isCenterIsland ? Tokens.outlineActive : Tokens.outlineSubtle
                                implicitWidth: trayBadge.implicitWidth + 12
                                implicitHeight: 18

                                ThemedText {
                                    id: trayBadge

                                    anchors.centerIn: parent
                                    text: root.isCenterIsland ? "AUTO MORPH" : (root.activeLaneWidgets.length + (root.activeLaneWidgets.length === 1 ? " widget" : " widgets"))
                                    customSize: 10
                                    font.weight: Font.Bold
                                    color: root.isCenterIsland ? Tokens.accent : Tokens.textMuted
                                }
                            }
                        }

                        ThemedText {
                            Layout.fillWidth: true
                            text: root.slotDescription
                            customSize: Constants.sizeXs
                            color: Tokens.textMuted
                            wrapMode: Text.WordWrap
                        }
                    }

                    ThemedText {
                        visible: !root.isCenterIsland
                        text: "Middle-click bar to inspect"
                        customSize: 10
                        color: Tokens.textMuted
                    }
                }

                // Center Island Idle Selector + Auto Morph Note
                ColumnLayout {
                    visible: root.isCenterIsland
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? implicitHeight : 0
                    spacing: Tokens.spaceSm

                    SettingSegmented {
                        label: "Idle Content"
                        description: "Choose what stays visible in the center capsule when idle."
                        model: [
                            { "text": "Clock", "value": "clock" },
                            { "text": "Workspaces", "value": "workspaces" },
                            { "text": "Clock + Workspaces", "value": "clock_workspaces" }
                        ]
                        currentValue: SettingsService.islandCenterWidget
                        defaultValue: "clock_workspaces"
                        onActivated: (value) => SettingsService.islandCenterWidget = value
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: infoRow.implicitHeight + Tokens.spaceSm * 2
                        radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                        color: Tokens.surface1
                        border.width: 1
                        border.color: Tokens.outlineSubtle

                        RowLayout {
                            id: infoRow

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Tokens.spaceSm
                            spacing: Tokens.spaceXs

                            SvgIcon {
                                icon: "pixel-info"
                                iconSize: 14
                                iconColor: Tokens.accent
                                flat: true
                                Layout.alignment: Qt.AlignVCenter
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: "Notifications, event toasts, media alerts, and overview morphs on the Center Island remain automatic."
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }

                // Editable Lane Widget Chips Flow
                Flow {
                    visible: !root.isCenterIsland
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: root.isCenterIsland ? [] : root.activeLaneWidgets

                        delegate: Rectangle {
                            id: widgetChip

                            required property string modelData
                            required property int index
                            readonly property string instId: modelData
                            readonly property bool selected: root.selectedWidgetId === instId

                            implicitWidth: chipInner.implicitWidth + Tokens.spaceSm
                            implicitHeight: 34
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                            antialiasing: !Tokens.pixelMode
                            color: widgetChip.selected
                                ? Tokens.surfaceAccentWarm
                                : (chipBodyMouse.containsMouse ? Tokens.surface2 : Tokens.surface1)
                            border.width: widgetChip.selected ? Tokens.outlineWidth : 1
                            border.color: widgetChip.selected
                                ? Tokens.outlineActive
                                : (chipBodyMouse.containsMouse ? Tokens.outlineStrong : Tokens.outlineSubtle)

                            RowLayout {
                                id: chipInner

                                anchors.centerIn: parent
                                spacing: 4

                                Item {
                                    Layout.preferredWidth: chipLabelRow.implicitWidth + 6
                                    Layout.preferredHeight: 28

                                    RowLayout {
                                        id: chipLabelRow

                                        anchors.centerIn: parent
                                        spacing: 5

                                        SvgIcon {
                                            icon: root.iconForInstance(widgetChip.instId)
                                            iconSize: 13
                                            iconColor: widgetChip.selected ? Tokens.accent : Tokens.textPrimary
                                            flat: true
                                        }

                                        ThemedText {
                                            text: BarWidgetRegistry.displayName(widgetChip.instId, SettingsService.barWidgetConfigs)
                                            customSize: Constants.sizeXs + 1
                                            font.weight: widgetChip.selected ? Font.Bold : Font.DemiBold
                                            color: widgetChip.selected ? Tokens.accent : Tokens.textPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: chipBodyMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedWidgetId = widgetChip.selected ? "" : widgetChip.instId;
                                        }
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 1
                                    Layout.preferredHeight: 16
                                    color: Tokens.outlineSubtle
                                }

                                SvgIconButton {
                                    icon: "pixel-chevron-left"
                                    crisp: true
                                    iconSize: 10
                                    flat: true
                                    enabled: widgetChip.index > 0
                                    opacity: enabled ? 0.9 : 0.3
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 22
                                    onClicked: SettingsService.moveBarWidget(root.activeSlot, widgetChip.index, -1)
                                }

                                SvgIconButton {
                                    icon: "pixel-chevron-right"
                                    crisp: true
                                    iconSize: 10
                                    flat: true
                                    enabled: widgetChip.index < (root.activeLaneWidgets.length - 1)
                                    opacity: enabled ? 0.9 : 0.3
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 22
                                    onClicked: SettingsService.moveBarWidget(root.activeSlot, widgetChip.index, 1)
                                }

                                SvgIconButton {
                                    icon: "pixel-close"
                                    crisp: true
                                    iconSize: 10
                                    flat: true
                                    hoverColor: Tokens.danger
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 22
                                    onClicked: {
                                        if (widgetChip.selected)
                                            root.selectedWidgetId = "";
                                        SettingsService.removeBarWidget(root.activeSlot, widgetChip.index);
                                    }
                                }
                            }
                        }
                    }

                    // + Add chip
                    Rectangle {
                        id: addChip

                        implicitWidth: addChipRow.implicitWidth + Tokens.spaceMd * 1.5
                        implicitHeight: 34
                        radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                        antialiasing: !Tokens.pixelMode
                        color: root.pickerOpen
                            ? Tokens.surfaceAccentWarm
                            : (addChipMouse.containsMouse ? Tokens.surface2 : "transparent")
                        border.width: root.pickerOpen ? Tokens.outlineWidth : 1
                        border.color: root.pickerOpen
                            ? Tokens.outlineActive
                            : (addChipMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)

                        RowLayout {
                            id: addChipRow

                            anchors.centerIn: parent
                            spacing: 4

                            SvgIcon {
                                icon: root.pickerOpen ? "pixel-close" : "pixel-plus"
                                crisp: true
                                iconSize: 11
                                iconColor: (root.pickerOpen || addChipMouse.containsMouse) ? Tokens.accent : Tokens.textPrimary
                                flat: true
                            }

                            ThemedText {
                                text: root.pickerOpen ? "Close" : "Add"
                                customSize: Constants.sizeXs + 1
                                font.weight: Font.Bold
                                color: (root.pickerOpen || addChipMouse.containsMouse) ? Tokens.accent : Tokens.textPrimary
                            }
                        }

                        MouseArea {
                            id: addChipMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.pickerOpen = !root.pickerOpen
                        }
                    }
                }

                // Compact Add-Widget Picker Grid
                Rectangle {
                    visible: !root.isCenterIsland && root.pickerOpen
                    Layout.fillWidth: true
                    Layout.preferredHeight: visible ? (pickerCol.implicitHeight + Tokens.spaceMd * 2) : 0
                    implicitHeight: pickerCol.implicitHeight + Tokens.spaceMd * 2
                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                    color: Tokens.surface1
                    border.width: 1
                    border.color: Tokens.outlineStrong

                    ColumnLayout {
                        id: pickerCol

                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.margins: Tokens.spaceMd
                        spacing: Tokens.spaceXs

                        ThemedText {
                            text: root.isCompactSlot ? "ADD COMPACT WIDGET" : "ADD WIDGET TO " + root.slotDisplayTitle.toUpperCase()
                            customSize: 10
                            font.weight: Font.Bold
                            color: Tokens.textMuted
                        }

                        Flow {
                            Layout.fillWidth: true
                            spacing: Tokens.spaceXs

                            Repeater {
                                model: root.catalogWidgets

                                delegate: Rectangle {
                                    id: pickOption

                                    required property var modelData
                                    readonly property bool alreadyAdded: !modelData.allowMultiple && root.isBaseTypeInLane(modelData.id)

                                    implicitWidth: pickOptRow.implicitWidth + Tokens.spaceMd
                                    implicitHeight: 30
                                    radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                                    color: pickOption.alreadyAdded
                                        ? Tokens.surface0
                                        : (pickOptMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2)
                                    border.width: 1
                                    border.color: pickOption.alreadyAdded
                                        ? Tokens.outlineSubtle
                                        : (pickOptMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineStrong)
                                    opacity: pickOption.alreadyAdded ? 0.45 : 1.0

                                    RowLayout {
                                        id: pickOptRow

                                        anchors.centerIn: parent
                                        spacing: 4

                                        SvgIcon {
                                            icon: pickOption.modelData.icon || "pixel-apps"
                                            iconSize: 12
                                            iconColor: (pickOptMouse.containsMouse && !pickOption.alreadyAdded) ? Tokens.accent : Tokens.textPrimary
                                            flat: true
                                        }

                                        ThemedText {
                                            text: pickOption.modelData.label
                                            customSize: Constants.sizeXs + 1
                                            font.weight: Font.DemiBold
                                            color: pickOption.alreadyAdded ? Tokens.textMuted : Tokens.textPrimary
                                        }
                                    }

                                    MouseArea {
                                        id: pickOptMouse

                                        anchors.fill: parent
                                        enabled: !pickOption.alreadyAdded
                                        hoverEnabled: true
                                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                        onClicked: {
                                            const addedId = SettingsService.addBarWidget(root.activeSlot, pickOption.modelData.id);
                                            root.pickerOpen = false;
                                            if (addedId !== "" && (pickOption.modelData.id === "custom_button" || pickOption.modelData.id === "spacer" || pickOption.modelData.id === "active_window"))
                                                root.selectedWidgetId = addedId;
                                        }
                                    }

                                    ThemedTooltip {
                                        visible: pickOptMouse.containsMouse && String(pickOption.modelData.description || "") !== ""
                                        text: pickOption.alreadyAdded
                                            ? (pickOption.modelData.label + " is already in this slot")
                                            : String(pickOption.modelData.description || "")
                                    }
                                }
                            }
                        }
                    }
                }

                // Inline Config Panel for Selected Widget Chip (collapses strictly to 0px when inactive)
                Loader {
                    id: configLoader

                    active: root.hasValidSelection
                    visible: active
                    Layout.fillWidth: true
                    Layout.preferredHeight: (active && item) ? item.implicitHeight : 0
                    Layout.topMargin: visible ? Tokens.space2Xs : 0

                    sourceComponent: Component {
                        Rectangle {
                            id: configCard

                            readonly property string instId: root.selectedWidgetId
                            readonly property string wType: BarWidgetRegistry.baseType(instId)
                            readonly property var cfg: BarWidgetRegistry.resolvedConfig(instId, SettingsService.barWidgetConfigs)
                            readonly property var defaults: BarWidgetRegistry.defaultConfigFor(wType)

                            implicitHeight: cfgCol.implicitHeight + Tokens.spaceMd * 2
                            radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                            color: Tokens.surface1
                            border.width: Tokens.outlineWidth
                            border.color: Tokens.outlineActive

                            function patchConfig(patch) {
                                SettingsService.setWidgetConfig(configCard.instId, patch);
                            }

                            function syncTextFields() {
                                if (!cbLabelField.activeFocus)
                                    cbLabelField.text = String(configCard.cfg.label || "");
                                if (!cbIconField.activeFocus)
                                    cbIconField.text = String(configCard.cfg.icon || "pixel-sparkles");
                                if (!cbTooltipField.activeFocus)
                                    cbTooltipField.text = String(configCard.cfg.tooltip || "");
                                if (!awFallbackField.activeFocus)
                                    awFallbackField.text = String(configCard.cfg.fallbackText || "Desktop");
                                if (!clickActionField.activeFocus)
                                    clickActionField.text = String(configCard.cfg.onClickAction || "");
                                if (!midActionField.activeFocus)
                                    midActionField.text = String(configCard.cfg.onMiddleClickAction || "");
                                if (!scrollUpField.activeFocus)
                                    scrollUpField.text = String(configCard.cfg.onScrollUpAction || "");
                                if (!scrollDownField.activeFocus)
                                    scrollDownField.text = String(configCard.cfg.onScrollDownAction || "");
                            }

                            Component.onCompleted: syncTextFields()
                            onInstIdChanged: syncTextFields()

                            Connections {
                                target: SettingsService

                                function onBarWidgetConfigsChanged() {
                                    configCard.syncTextFields();
                                }
                            }

                            ColumnLayout {
                                id: cfgCol

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                anchors.margins: Tokens.spaceMd
                                spacing: Tokens.spaceSm

                                RowLayout {
                                    Layout.fillWidth: true

                                    SvgIcon {
                                        icon: root.iconForInstance(configCard.instId)
                                        iconSize: 14
                                        iconColor: Tokens.accent
                                        flat: true
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: BarWidgetRegistry.displayName(configCard.instId, SettingsService.barWidgetConfigs).toUpperCase() + "  ·  " + configCard.instId
                                        customSize: 10
                                        font.weight: Font.Bold
                                        color: Tokens.accent
                                        elide: Text.ElideRight
                                    }

                                    VeyraButton {
                                        text: "Done"
                                        variant: "ghost"
                                        implicitHeight: 26
                                        onClicked: root.selectedWidgetId = ""
                                    }
                                }

                                SettingToggle {
                                    visible: configCard.wType !== "spacer"
                                    label: "Show Icon"
                                    description: "Display widget icon where supported."
                                    checked: Boolean(configCard.cfg.showIcon)
                                    defaultValue: Boolean(configCard.defaults.showIcon)
                                    onToggled: (checked) => configCard.patchConfig({ "showIcon": checked })
                                }

                                SettingToggle {
                                    visible: configCard.wType !== "spacer"
                                    label: "Show Label"
                                    description: "Display widget text label where supported."
                                    checked: Boolean(configCard.cfg.showLabel)
                                    defaultValue: Boolean(configCard.defaults.showLabel)
                                    onToggled: (checked) => configCard.patchConfig({ "showLabel": checked })
                                }

                                SettingSpinBox {
                                    visible: configCard.wType !== "spacer"
                                    label: "Scale"
                                    description: "Resize this widget instance independently."
                                    from: 70
                                    to: 150
                                    stepSize: 5
                                    value: Math.round((Number(configCard.cfg.scale) || 1.0) * 100)
                                    defaultValue: 100
                                    suffix: "%"
                                    onMoved: (value) => configCard.patchConfig({ "scale": Math.max(70, Math.min(150, Math.round(value))) / 100 })
                                }

                                SettingSpinBox {
                                    visible: configCard.wType === "spacer"
                                    label: "Spacer Width"
                                    description: "Horizontal transparent gap width in pixels."
                                    from: 4
                                    to: 160
                                    stepSize: 4
                                    value: Math.max(4, Math.min(160, Math.round(Number(configCard.cfg.width) || 16)))
                                    defaultValue: 16
                                    suffix: "px"
                                    onMoved: (value) => configCard.patchConfig({ "width": Math.max(4, Math.min(160, Math.round(value))) })
                                }

                                // Custom Button fields
                                VeyraTextField {
                                    id: cbLabelField

                                    visible: configCard.wType === "custom_button"
                                    Layout.fillWidth: true
                                    label: "Label"
                                    placeholderText: "Action"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "label": text })
                                }

                                VeyraTextField {
                                    id: cbIconField

                                    visible: configCard.wType === "custom_button"
                                    Layout.fillWidth: true
                                    label: "Icon"
                                    placeholderText: "pixel-sparkles"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "icon": text.trim() || "pixel-sparkles" })
                                }

                                Flow {
                                    visible: configCard.wType === "custom_button"
                                    Layout.fillWidth: true
                                    spacing: Tokens.space2Xs

                                    Repeater {
                                        model: root.quickIcons

                                        delegate: Rectangle {
                                            required property string modelData
                                            readonly property bool active: String(configCard.cfg.icon || "pixel-sparkles") === modelData

                                            width: 28
                                            height: 28
                                            radius: Tokens.pixelMode ? 0 : Tokens.radiusSm
                                            color: active ? Tokens.surfaceAccentWarm : Tokens.surface2
                                            border.width: 1
                                            border.color: active ? Tokens.outlineActive : Tokens.outlineSubtle

                                            SvgIcon {
                                                anchors.centerIn: parent
                                                icon: modelData
                                                iconSize: 14
                                                iconColor: active ? Tokens.accent : Tokens.textPrimary
                                                flat: true
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    cbIconField.text = modelData;
                                                    configCard.patchConfig({ "icon": modelData });
                                                }
                                            }
                                        }
                                    }
                                }

                                VeyraTextField {
                                    id: cbTooltipField

                                    visible: configCard.wType === "custom_button"
                                    Layout.fillWidth: true
                                    label: "Tooltip"
                                    placeholderText: "Optional hover tooltip"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "tooltip": text })
                                }

                                // Active Window fields
                                SettingSpinBox {
                                    visible: configCard.wType === "active_window"
                                    label: "Max Width"
                                    description: "Maximum width before truncating the window title."
                                    from: 80
                                    to: 360
                                    stepSize: 10
                                    value: Math.max(80, Math.min(360, Math.round(Number(configCard.cfg.maxWidth) || 180)))
                                    defaultValue: 180
                                    suffix: "px"
                                    onMoved: (value) => configCard.patchConfig({ "maxWidth": Math.max(80, Math.min(360, Math.round(value))) })
                                }

                                VeyraTextField {
                                    id: awFallbackField

                                    visible: configCard.wType === "active_window"
                                    Layout.fillWidth: true
                                    label: "Empty Desktop Label"
                                    placeholderText: "Desktop"
                                    showSubmitHint: true
                                    onEditingFinished: configCard.patchConfig({ "fallbackText": text })
                                }

                                // Action bindings (2-column compact grid on wider trays)
                                ColumnLayout {
                                    visible: configCard.wType !== "spacer"
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: "ACTIONS"
                                        customSize: 10
                                        font.weight: Font.Bold
                                        color: Tokens.textMuted
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        text: "Shell command, widget:<id>, ipc:<target> <fn>, or hypr:<cmd>. Leave blank for default."
                                        customSize: 10
                                        color: Tokens.textMuted
                                        wrapMode: Text.WordWrap
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: width >= 520 ? 2 : 1
                                        columnSpacing: Tokens.spaceSm
                                        rowSpacing: Tokens.spaceSm

                                        VeyraTextField {
                                            id: clickActionField

                                            Layout.fillWidth: true
                                            label: "Left-Click Action"
                                            placeholderText: "e.g. kitty or widget:controlCenter"
                                            showSubmitHint: true
                                            onEditingFinished: configCard.patchConfig({ "onClickAction": text.trim() })
                                        }

                                        VeyraTextField {
                                            id: midActionField

                                            Layout.fillWidth: true
                                            label: "Middle-Click Action"
                                            placeholderText: "Blank opens this panel"
                                            showSubmitHint: true
                                            onEditingFinished: configCard.patchConfig({ "onMiddleClickAction": text.trim() })
                                        }

                                        VeyraTextField {
                                            id: scrollUpField

                                            Layout.fillWidth: true
                                            label: "Scroll Up Action"
                                            placeholderText: "Optional wheel-up command"
                                            showSubmitHint: true
                                            onEditingFinished: configCard.patchConfig({ "onScrollUpAction": text.trim() })
                                        }

                                        VeyraTextField {
                                            id: scrollDownField

                                            Layout.fillWidth: true
                                            label: "Scroll Down Action"
                                            placeholderText: "Optional wheel-down command"
                                            showSubmitHint: true
                                            onEditingFinished: configCard.patchConfig({ "onScrollDownAction": text.trim() })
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
