import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Window Rules & Displays"
    pageDescription: "Control where apps open and save reliable layouts for each of your displays."
    pageIcon: "pixel-window"
    activeSubTab: "displays"

    property var pendingMonitors: []
    property int selectedMonitorIndex: 0
    property var customRules: []
    property string monitorStatus: ""
    property string rulesStatus: ""
    property string sessionStatus: ""
    property int revertSecondsLeft: 15
    property var detectedGpus: []
    property string sessionGpuProfile: "auto"
    property bool sessionUseUwsm: false
    property bool sessionNoHardwareCursors: false
    property string sessionPrimaryMonitor: ""
    property int sessionPersistentWorkspaces: 3
    property bool ruleFloat: true
    property bool ruleCenter: false
    property bool rulePin: false
    property bool ruleMaximize: false
    property bool ruleNoBlur: false
    property bool ruleNoShadow: false
    property bool ruleNoAnim: false
    property bool ruleNoFocus: false
    property real ruleOpacity: 1.0
    property int ruleRounding: 0
    property string ruleMonitor: ""
    property var openClients: []
    property var openClientKeys: []
    property var openClientTextMap: ({})
    property int selectedClientIndex: -1
    property int editingRuleIndex: -1

    readonly property var selectedMonitor: selectedMonitorIndex >= 0 && selectedMonitorIndex < pendingMonitors.length
        ? pendingMonitors[selectedMonitorIndex] : null
    readonly property var monitorNames: pendingMonitors.map((monitor) => monitor.output)
    readonly property var monitorModes: selectedMonitor
        ? ["preferred"].concat(selectedMonitor.availableModes || []) : ["preferred"]

    function refreshMonitors() {
        monitorReadProc.running = false;
        monitorReadProc.running = true;
    }

    function refreshOpenClients() {
        clientsReadProc.running = false;
        clientsReadProc.running = true;
    }

    function updateSelectedMonitor(key, value) {
        if (!selectedMonitor)
            return;
        const next = pendingMonitors.slice();
        const updated = Object.assign({}, selectedMonitor);
        updated[key] = value;
        next[selectedMonitorIndex] = updated;
        pendingMonitors = next;
    }

    function syncMonitorPositionField() {
        monitorPositionField.text = selectedMonitor ? selectedMonitor.position : "auto";
    }

    onSelectedMonitorIndexChanged: Qt.callLater(function() { root.syncMonitorPositionField(); })

    function refreshSessionSettings() {
        sessionReadProc.running = false;
        sessionReadProc.running = true;
    }

    function saveSessionSettings() {
        sessionStatus = "Saving Graphics, Workspaces & Session settings…";
        sessionSaveProc.stdinEnabled = true;
        sessionSaveProc.command = ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "save-session"];
        sessionSaveProc.running = false;
        sessionSaveProc.running = true;
        sessionSaveProc.write(JSON.stringify({
            gpuProfile: root.sessionGpuProfile,
            useUwsm: root.sessionUseUwsm,
            noHardwareCursors: root.sessionNoHardwareCursors,
            primaryMonitor: root.sessionPrimaryMonitor,
            persistentWorkspaces: root.sessionPersistentWorkspaces
        }) + "\n");
        sessionSaveProc.stdinEnabled = false;
    }

    function arrangeSideBySide() {
        if (pendingMonitors.length === 0)
            return;
        const next = [];
        let cursorX = 0;
        for (let i = 0; i < pendingMonitors.length; i++) {
            const m = Object.assign({}, pendingMonitors[i]);
            m.position = cursorX + "x0";
            next.push(m);
            const parts = String(m.currentMode || "1920x1080").split("@")[0].split("x");
            const w = Math.max(640, Math.round((Number(parts[0]) || 1920) / Math.max(0.5, Number(m.scale) || 1)));
            cursorX += w;
        }
        pendingMonitors = next;
        syncMonitorPositionField();
        monitorStatus = "Arranged displays side-by-side. Click Apply Display Settings to test.";
    }

    function placeSelectedRelative(dir) {
        if (pendingMonitors.length < 2 || !selectedMonitor)
            return;
        const otherIdx = selectedMonitorIndex === 0 ? 1 : 0;
        const ref = pendingMonitors[otherIdx];
        const refPos = String(ref.position || "0x0").split("x");
        const rx = Number(refPos[0]) || 0;
        const ry = Number(refPos[1]) || 0;
        const refDims = String(ref.currentMode || "1920x1080").split("@")[0].split("x");
        const rw = Math.round((Number(refDims[0]) || 1920) / Math.max(0.5, Number(ref.scale) || 1));
        const rh = Math.round((Number(refDims[1]) || 1080) / Math.max(0.5, Number(ref.scale) || 1));
        const selDims = String(selectedMonitor.currentMode || "1920x1080").split("@")[0].split("x");
        const sw = Math.round((Number(selDims[0]) || 1920) / Math.max(0.5, Number(selectedMonitor.scale) || 1));
        const sh = Math.round((Number(selDims[1]) || 1080) / Math.max(0.5, Number(selectedMonitor.scale) || 1));
        let nx = rx;
        let ny = ry;
        if (dir === "right") nx = rx + rw;
        else if (dir === "left") nx = Math.max(0, rx - sw);
        else if (dir === "above") ny = Math.max(0, ry - sh);
        else if (dir === "below") ny = ry + rh;
        updateSelectedMonitor("position", nx + "x" + ny);
        syncMonitorPositionField();
    }

    function applyAndSaveMonitors() {
        if (pendingMonitors.length === 0)
            return;
        applyCurrentDialog.open();
    }

    function commitApplyAndSaveMonitors() {
        monitorStatus = "Applying display configuration…";
        saveMonitorProc.stdinEnabled = true;
        saveMonitorProc.command = ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "save-monitors"];
        saveMonitorProc.running = false;
        saveMonitorProc.running = true;
        saveMonitorProc.write(JSON.stringify(pendingMonitors) + "\n");
        saveMonitorProc.stdinEnabled = false;
    }

    function confirmAppliedMonitors() {
        revertCountdownTimer.stop();
        confirmDisplayDialog.close();
        confirmMonitorProc.running = false;
        confirmMonitorProc.running = true;
    }

    function revertAppliedMonitors() {
        revertCountdownTimer.stop();
        confirmDisplayDialog.close();
        monitorStatus = "Reverting to previous display settings…";
        revertMonitorProc.running = false;
        revertMonitorProc.running = true;
    }

    function addWindowRule() {
        const className = ruleClassField.text.trim();
        const title = ruleTitleField.text.trim();
        const workspace = ruleWorkspaceField.text.trim();
        if (!className && !title) {
            rulesStatus = "Enter an application class or a window title.";
            return;
        }
        const next = customRules.slice();
        const updatedRule = {
            class: className,
            title: title,
            float: ruleFloat,
            center: ruleCenter,
            pin: rulePin,
            maximize: ruleMaximize,
            no_blur: ruleNoBlur,
            no_shadow: ruleNoShadow,
            no_anim: ruleNoAnim,
            no_focus: ruleNoFocus,
            opacity: ruleOpacity,
            rounding: ruleRounding,
            workspace: workspace,
            monitor: ruleMonitorField.text.trim()
        };
        if (editingRuleIndex >= 0 && editingRuleIndex < next.length) {
            next[editingRuleIndex] = updatedRule;
            rulesStatus = "Rule updated. Save your rules to write the Hyprland file.";
        } else {
            next.push(updatedRule);
            rulesStatus = "Rule added. Save your rules to write the Hyprland file.";
        }
        customRules = next;
        editingRuleIndex = -1;
        selectedClientIndex = -1;
        ruleClassField.text = "";
        ruleTitleField.text = "";
        ruleWorkspaceField.text = "";
        ruleFloat = true;
        ruleCenter = false;
        rulePin = false;
        ruleMaximize = false;
        ruleNoBlur = false;
        ruleNoShadow = false;
        ruleNoAnim = false;
        ruleNoFocus = false;
        ruleOpacity = 1.0;
        ruleRounding = 0;
        ruleMonitor = "";
        ruleMonitorField.text = "";
    }

    function editWindowRule(index) {
        if (index < 0 || index >= customRules.length)
            return;
        const rule = customRules[index];
        editingRuleIndex = index;
        ruleClassField.text = rule.class || "";
        ruleTitleField.text = rule.title || "";
        ruleWorkspaceField.text = rule.workspace || "";
        ruleFloat = !!rule.float;
        ruleCenter = !!rule.center;
        rulePin = !!rule.pin;
        ruleMaximize = !!rule.maximize;
        ruleNoBlur = !!rule.no_blur;
        ruleNoShadow = !!rule.no_shadow;
        ruleNoAnim = !!rule.no_anim;
        ruleNoFocus = !!rule.no_focus;
        ruleOpacity = Number(rule.opacity || 1.0);
        ruleRounding = Number(rule.rounding || 0);
        ruleMonitor = rule.monitor || "";
        ruleMonitorField.text = ruleMonitor;
        rulesStatus = "Editing rule. Save changes to write the Hyprland file.";
    }

    function removeWindowRule(index) {
        const next = customRules.slice();
        next.splice(index, 1);
        customRules = next;
        if (editingRuleIndex === index)
            editingRuleIndex = -1;
        else if (editingRuleIndex > index)
            editingRuleIndex -= 1;
        rulesStatus = "Rule removed. Save your rules to update the Hyprland file.";
    }

    function saveWindowRules() {
        rulesStatus = "Saving custom window rules…";
        saveRulesProc.stdinEnabled = true;
        saveRulesProc.command = ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "save-rules"];
        saveRulesProc.running = false;
        saveRulesProc.running = true;
        saveRulesProc.write(JSON.stringify(customRules) + "\n");
        saveRulesProc.stdinEnabled = false;
    }

    Component.onCompleted: {
        refreshMonitors();
        refreshOpenClients();
        refreshSessionSettings();
        rulesReadProc.running = true;
    }

    stickyHeader: SettingsSubTabBar {
        currentTab: root.activeSubTab
        tabs: [
            { id: "displays", label: "Displays", icon: "pixel-monitor", badge: root.pendingMonitors.length > 0 ? String(root.pendingMonitors.length) : "" },
            { id: "rules", label: "Window Rules", icon: "pixel-window", badge: root.customRules.length > 0 ? String(root.customRules.length) : "" },
            { id: "session", label: "Workspaces & GPU", icon: "pixel-cpu", badge: root.detectedGpus.length > 0 ? String(root.detectedGpus.length) : "" }
        ]
        onTabSelected: (tabId) => {
            root.activeSubTab = tabId;
            root.resetScroll();
        }
    }

    // ── Sub-Tab 1: Displays ─────────────────────────────────────────────────────
    SettingsBentoGrid {
        id: displaysGrid

        subTabKey: "displays"
        visible: root.activeSubTab === "displays"

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Connected Displays"
            icon: "pixel-monitor"
            summary: root.pendingMonitors.length > 0
                ? root.pendingMonitors.length + " detected" + (root.selectedMonitor ? " · " + root.selectedMonitor.output : "")
                : "Scanning"
            badge: root.pendingMonitors.length ? root.pendingMonitors.length + " DETECTED" : "SCANNING"
            collapsible: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                ThemedText {
                    Layout.fillWidth: true
                    text: root.selectedMonitor
                        ? (root.selectedMonitor.description || root.selectedMonitor.output) + " · " + root.selectedMonitor.output
                        : "No monitor information loaded"
                    color: Tokens.textMuted
                    customSize: Constants.sizeXs + 1
                    elide: Text.ElideRight
                }

                VeyraButton {
                    text: "Refresh"
                    onClicked: root.refreshMonitors()
                }
            }

            ThemedSelect {
                label: "Display"
                description: "Choose which connected monitor to edit."
                model: root.monitorNames
                currentIndex: root.selectedMonitorIndex
                enabled: root.monitorNames.length > 0
                comboWidth: 200
                onActivated: (index) => root.selectedMonitorIndex = index
            }

            ThemedSelect {
                label: "Resolution & Refresh Rate"
                description: "Only modes reported by this display are offered."
                model: root.monitorModes
                currentIndex: root.selectedMonitor ? Math.max(0, root.monitorModes.indexOf(root.selectedMonitor.mode)) : 0
                enabled: !!root.selectedMonitor
                comboWidth: 200
                fallbackText: "Preferred"
                onActivated: (index) => root.updateSelectedMonitor("mode", root.monitorModes[index])
            }

            VeyraTextField {
                id: monitorPositionField

                Layout.fillWidth: true
                label: "Position"
                placeholderText: "auto or 0x0"
                showSubmitHint: true
                enabled: !!root.selectedMonitor
                Component.onCompleted: root.syncMonitorPositionField()
                onEditingFinished: root.updateSelectedMonitor("position", text.trim() || "auto")
            }

            InfoRow {
                label: "Current position"
                value: root.selectedMonitor ? root.selectedMonitor.position : "—"
                icon: "pixel-cursor"
            }

            // Visual Display Arrangement Preview & Quick Placement
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 112
                radius: Tokens.radiusMd
                color: Tokens.surface0
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineSubtle
                clip: true
                visible: root.pendingMonitors.length > 0

                Row {
                    anchors.centerIn: parent
                    spacing: 10

                    Repeater {
                        model: root.pendingMonitors

                        delegate: Rectangle {
                            required property var modelData
                            required property int index
                            readonly property bool isSelected: index === root.selectedMonitorIndex

                            width: Math.min(132, Math.max(88, Math.floor((parent.parent.width - 36) / Math.max(1, root.pendingMonitors.length))))
                            height: 76
                            radius: Tokens.radiusSm
                            color: isSelected ? Tokens.surfaceAccentStrong : Tokens.surface2
                            border.width: isSelected ? 2 : 1
                            border.color: isSelected ? Tokens.accent : Tokens.outlineSubtle

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                ThemedText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: modelData.output || ("Monitor " + (index + 1))
                                    customSize: 11
                                    font.bold: true
                                    color: isSelected ? Tokens.accent : Tokens.textPrimary
                                }

                                ThemedText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: String(modelData.currentMode || modelData.mode || "preferred").split("@")[0]
                                    customSize: 9
                                    color: Tokens.textMuted
                                }

                                ThemedText {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: (modelData.position || "auto") + " · " + Number(modelData.scale || 1).toFixed(2) + "x"
                                    customSize: 9
                                    color: Tokens.textMuted
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectedMonitorIndex = index
                            }
                        }
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 6
                visible: root.pendingMonitors.length > 1

                VeyraButton {
                    text: "Side-by-Side"
                    onClicked: root.arrangeSideBySide()
                }
                VeyraButton {
                    text: "Place Left"
                    onClicked: root.placeSelectedRelative("left")
                }
                VeyraButton {
                    text: "Place Right"
                    onClicked: root.placeSelectedRelative("right")
                }
                VeyraButton {
                    text: "Place Above"
                    onClicked: root.placeSelectedRelative("above")
                }
                VeyraButton {
                    text: "Place Below"
                    onClicked: root.placeSelectedRelative("below")
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Scaling, Rotation & Sync"
            icon: "pixel-sliders"
            collapsible: false

            SettingSpinBox {
                label: "Display Scale"
                description: "Fractional scaling for the selected monitor."
                from: 0.5
                to: 3.0
                stepSize: 0.05
                decimals: 2
                value: root.selectedMonitor ? root.selectedMonitor.scale : 1
                defaultValue: 1
                enabled: !!root.selectedMonitor
                onMoved: (value) => root.updateSelectedMonitor("scale", value)
            }

            SettingSegmented {
                label: "Display Rotation"
                description: "Rotate or flip the selected output. The saved setting is loaded by Hyprland on reload."
                model: [
                    { "text": "Normal", "value": 0 },
                    { "text": "90°", "value": 1 },
                    { "text": "180°", "value": 2 },
                    { "text": "270°", "value": 3 }
                ]
                currentValue: root.selectedMonitor ? Number(root.selectedMonitor.transform || 0) : 0
                enabled: !!root.selectedMonitor
                onActivated: (value) => root.updateSelectedMonitor("transform", value)
            }

            ThemedSelect {
                label: "Variable Refresh Rate"
                description: "Save an adaptive sync mode for this output; it takes effect on the next Hyprland reload."
                model: ["Follow global", "Off", "On", "Fullscreen", "Fullscreen video / game"]
                currentIndex: root.selectedMonitor ? Number(root.selectedMonitor.vrr || 0) + 1 : 1
                enabled: !!root.selectedMonitor
                comboWidth: 200
                onActivated: (index) => root.updateSelectedMonitor("vrr", index - 1)
            }

            RowLayout {
                Layout.fillWidth: true

                Item { Layout.fillWidth: true }

                VeyraButton {
                    variant: "primary"
                    text: "Apply Display Settings"
                    enabled: root.pendingMonitors.length > 0
                    onClicked: root.applyAndSaveMonitors()
                }
            }

            ThemedText {
                text: root.monitorStatus
                visible: text !== ""
                color: Tokens.accent
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            ThemedText {
                text: "Applying saves the connected display settings directly to ~/.config/hypr/monitors.lua and reloads Hyprland."
                color: Tokens.textMuted
                customSize: Constants.sizeXs
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Sub-Tab 2: Window Rules ─────────────────────────────────────────────────
    SettingsBentoGrid {
        id: rulesGrid

        subTabKey: "rules"
        visible: root.activeSubTab === "rules"

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Match Target & Placement"
            icon: "pixel-search"
            collapsible: false

            ThemedText {
                text: "Create simple per-application rules. Pick an open window or enter a class/title, then choose floating, centered, opacity, and workspace behavior."
                color: Tokens.textMuted
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            ThemedSelect {
                label: "Pick Open Window"
                description: "Select a currently open window to fill its application class automatically."
                model: root.openClientKeys
                textMap: root.openClientTextMap
                currentIndex: root.selectedClientIndex
                comboWidth: 200
                fallbackText: root.openClientKeys.length > 0 ? "Choose open window…" : "No open windows"
                enabled: root.openClientKeys.length > 0
                onActivated: (index) => {
                    if (index < 0 || index >= root.openClients.length)
                        return;
                    root.selectedClientIndex = index;
                    const picked = root.openClients[index];
                    ruleClassField.text = picked.class || "";
                    if (!picked.class && picked.title)
                        ruleTitleField.text = picked.title;
                    root.rulesStatus = "Filled from " + (picked.class || picked.title) + ". Adjust options and click Add Rule.";
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraButton {
                    text: "Refresh Windows"
                    onClicked: root.refreshOpenClients()
                }

                VeyraButton {
                    text: "Also Fill Title"
                    visible: root.selectedClientIndex >= 0
                        && root.selectedClientIndex < root.openClients.length
                        && String(root.openClients[root.selectedClientIndex].title || "") !== ""
                    onClicked: {
                        const picked = root.openClients[root.selectedClientIndex];
                        ruleTitleField.text = picked.title || "";
                    }
                }

                Item { Layout.fillWidth: true }

                ThemedText {
                    visible: root.openClients.length > 0
                    text: root.openClients.length + " open"
                    customSize: Constants.sizeXs
                    color: Tokens.textMuted
                }
            }

            VeyraTextField {
                id: ruleClassField

                Layout.fillWidth: true
                label: "Application class / app ID"
                placeholderText: "firefox, kitty, org.kde.dolphin"
            }

            VeyraTextField {
                id: ruleTitleField

                Layout.fillWidth: true
                label: "Window title (optional)"
                placeholderText: "Settings, Picture-in-Picture"
            }

            VeyraTextField {
                id: ruleWorkspaceField

                Layout.fillWidth: true
                label: "Workspace (optional)"
                placeholderText: "e.g. 3 or name:work"
            }

            VeyraTextField {
                id: ruleMonitorField

                Layout.fillWidth: true
                label: "Target monitor (optional)"
                placeholderText: "e.g. DP-1 or eDP-1"
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Custom Window Rules"
            icon: "pixel-sliders"
            summary: root.customRules.length + (root.customRules.length === 1 ? " rule" : " rules")
            badge: root.customRules.length + " RULES"
            collapsible: false

            SettingToggle {
                label: "Float window"
                description: "Open matching windows as floating windows."
                Binding on checked { value: root.ruleFloat }
                onToggled: (value) => root.ruleFloat = value
            }

            SettingToggle {
                label: "Center window"
                description: "Center the window. This also enables floating."
                Binding on checked { value: root.ruleCenter }
                onToggled: (value) => {
                    root.ruleCenter = value;
                    if (value)
                        root.ruleFloat = true;
                }
            }

            SettingToggle {
                label: "Pin to all workspaces"
                description: "Keep a floating window visible across workspaces."
                Binding on checked { value: root.rulePin }
                onToggled: (value) => { root.rulePin = value; if (value) root.ruleFloat = true; }
            }

            SettingToggle {
                label: "Maximize window"
                description: "Open the matching window maximized."
                Binding on checked { value: root.ruleMaximize }
                onToggled: (value) => root.ruleMaximize = value
            }

            SettingSpinBox {
                label: "Opacity"
                description: "100% leaves the application fully opaque."
                from: 50
                to: 100
                stepSize: 5
                value: Math.round(root.ruleOpacity * 100)
                defaultValue: 100
                suffix: "%"
                onMoved: (value) => root.ruleOpacity = value / 100
            }

            SettingSpinBox {
                label: "Window corner radius"
                description: "Override the global rounding for this application. Zero uses the global setting."
                from: 0
                to: 40
                stepSize: 1
                value: root.ruleRounding
                defaultValue: 0
                suffix: " px"
                onMoved: (value) => root.ruleRounding = value
            }

            SettingToggle {
                label: "Disable blur"
                description: "Keep this application's window background sharp."
                Binding on checked { value: root.ruleNoBlur }
                onToggled: (value) => root.ruleNoBlur = value
            }

            SettingToggle {
                label: "Disable shadow"
                description: "Remove the compositor shadow from this window."
                Binding on checked { value: root.ruleNoShadow }
                onToggled: (value) => root.ruleNoShadow = value
            }

            SettingToggle {
                label: "Disable animations"
                description: "Open and switch this window without window animations."
                Binding on checked { value: root.ruleNoAnim }
                onToggled: (value) => root.ruleNoAnim = value
            }

            SettingToggle {
                label: "Do not focus on open"
                description: "Open the matching window without taking keyboard focus."
                Binding on checked { value: root.ruleNoFocus }
                onToggled: (value) => root.ruleNoFocus = value
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraButton {
                    variant: "primary"
                    text: root.editingRuleIndex >= 0 ? "Update Rule" : "Add Rule"
                    onClicked: root.addWindowRule()
                }

                VeyraButton {
                    text: "Cancel Edit"
                    visible: root.editingRuleIndex >= 0
                    onClicked: {
                        root.editingRuleIndex = -1;
                        root.selectedClientIndex = -1;
                        ruleClassField.text = "";
                        ruleTitleField.text = "";
                        ruleWorkspaceField.text = "";
                        root.ruleFloat = true;
                        root.ruleCenter = false;
                        root.rulePin = false;
                        root.ruleMaximize = false;
                        root.ruleNoBlur = false;
                        root.ruleNoShadow = false;
                        root.ruleNoAnim = false;
                        root.ruleNoFocus = false;
                        root.ruleOpacity = 1.0;
                        root.ruleRounding = 0;
                        root.ruleMonitor = "";
                        ruleMonitorField.text = "";
                    }
                }

                VeyraButton {
                    text: "Save Rules"
                    enabled: root.customRules.length >= 0
                    onClicked: root.saveWindowRules()
                }
            }

            ThemedText {
                text: root.rulesStatus
                visible: text !== ""
                color: Tokens.accent
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }

        AppGroup {
            Layout.columnSpan: rulesGrid.columns
            title: "Saved Window Rules"
            icon: "pixel-window"
            summary: root.customRules.length + (root.customRules.length === 1 ? " saved" : " saved")
            collapsible: false
            showDividers: false

            SettingsBentoGrid {
                visible: root.customRules.length > 0
                Layout.fillWidth: true

                Repeater {
                    model: root.customRules

                    delegate: Card {
                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: 66
                        contentPadding: Constants.sizeSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: root.editingRuleIndex === index ? Tokens.outlineActive : Tokens.outlineSubtle

                        RowLayout {
                            anchors.fill: parent
                            spacing: Constants.sizeSm

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                ThemedText {
                                    text: modelData.class || ("Title: " + modelData.title)
                                    font.bold: true
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                ThemedText {
                                    text: (modelData.float ? "Floating" : "Tiled")
                                        + (modelData.center ? " · Centered" : "")
                                        + (modelData.pin ? " · Pinned" : "")
                                        + (modelData.maximize ? " · Maximized" : "")
                                        + (modelData.no_blur ? " · No blur" : "")
                                        + (modelData.no_shadow ? " · No shadow" : "")
                                        + (modelData.no_anim ? " · No animations" : "")
                                        + (modelData.opacity < 1 ? " · " + Math.round(modelData.opacity * 100) + "% opacity" : "")
                                        + (modelData.rounding ? " · " + modelData.rounding + "px rounding" : "")
                                        + (modelData.workspace ? " · Workspace " + modelData.workspace : "")
                                        + (modelData.monitor ? " · " + modelData.monitor : "")
                                    color: Tokens.textMuted
                                    customSize: Constants.sizeXs
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            VeyraButton {
                                text: "Edit"
                                onClicked: root.editWindowRule(index)
                            }

                            VeyraButton {
                                variant: "danger"
                                text: "Remove"
                                onClicked: root.removeWindowRule(index)
                            }
                        }
                    }
                }
            }

            ThemedText {
                visible: root.customRules.length === 0
                text: "No custom rules yet."
                color: Tokens.textMuted
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            ThemedText {
                text: "Saved rules are written to ~/.config/hypr/windowrules.local.lua. They take effect after the updated Veyra Hyprland rules module is installed and Hyprland is reloaded."
                color: Tokens.textMuted
                customSize: Constants.sizeXs
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }

    // ── Sub-Tab 3: Workspaces & GPU ────────────────────────────────────────────
    SettingsBentoGrid {
        id: sessionGrid

        subTabKey: "session"
        visible: root.activeSubTab === "session"

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Workspaces & Primary Display"
            icon: "pixel-layers"
            collapsible: false

            ThemedSelect {
                label: "Primary Monitor"
                description: "Pin default workspaces (1..N) and the Gaming workspace to a specific display, or leave Auto."
                model: ["Auto (Monitor-Agnostic)"].concat(root.monitorNames)
                currentIndex: {
                    if (!root.sessionPrimaryMonitor)
                        return 0;
                    const idx = root.monitorNames.indexOf(root.sessionPrimaryMonitor);
                    return idx >= 0 ? idx + 1 : 0;
                }
                comboWidth: 210
                onActivated: (index) => {
                    root.sessionPrimaryMonitor = index === 0 ? "" : root.monitorNames[index - 1];
                }
            }

            SettingSpinBox {
                label: "Persistent Workspaces"
                description: "Number of numbered workspaces kept always-created on your primary monitor (0 = fully dynamic)."
                from: 0
                to: 9
                stepSize: 1
                value: root.sessionPersistentWorkspaces
                defaultValue: 3
                allowOff: true
                offText: "Dynamic"
                onMoved: (value) => root.sessionPersistentWorkspaces = Math.round(value)
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Graphics, Cursor & Session"
            icon: "pixel-cpu"
            collapsible: false

            InfoRow {
                label: "Detected GPUs"
                icon: "pixel-monitor"
                value: {
                    if (!root.detectedGpus || root.detectedGpus.length === 0)
                        return "Detecting…";
                    return root.detectedGpus.map((g) => g.vendor + " (" + g.slot + ")").join(" · ");
                }
            }

            ThemedSelect {
                label: "GPU Environment Profile"
                description: "Writes ~/.config/uwsm/env.local & userprefs.local.lua (takes effect on next login)."
                model: [
                    "Auto (AMD / Intel / Default Mesa)",
                    "Hybrid Intel + NVIDIA Laptop",
                    "Hybrid AMD + NVIDIA Laptop",
                    "NVIDIA-Only Desktop"
                ]
                currentIndex: {
                    const vals = ["auto", "hybrid-intel-nvidia", "hybrid-amd-nvidia", "nvidia-only"];
                    const idx = vals.indexOf(root.sessionGpuProfile);
                    return idx >= 0 ? idx : 0;
                }
                comboWidth: 240
                onActivated: (index) => {
                    const vals = ["auto", "hybrid-intel-nvidia", "hybrid-amd-nvidia", "nvidia-only"];
                    root.sessionGpuProfile = vals[index] || "auto";
                }
            }

            SettingToggle {
                label: "Disable Hardware Cursors (NVIDIA Fix)"
                description: "Use software cursors immediately if your pointer flickers or disappears on NVIDIA."
                checked: root.sessionNoHardwareCursors
                onToggled: (value) => root.sessionNoHardwareCursors = value
            }

            SettingToggle {
                label: "UWSM Session Integration"
                description: "Launch keybind apps via uwsm app -- when your Hyprland session is managed by UWSM."
                checked: root.sessionUseUwsm
                onToggled: (value) => root.sessionUseUwsm = value
            }

            RowLayout {
                Layout.fillWidth: true

                Item { Layout.fillWidth: true }

                VeyraButton {
                    variant: "primary"
                    text: "Save Workspaces & GPU"
                    onClicked: root.saveSessionSettings()
                }
            }

            ThemedText {
                text: root.sessionStatus
                visible: text !== ""
                color: Tokens.accent
                customSize: Constants.sizeXs + 1
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }
        }
    }

    Dialog {
        id: applyCurrentDialog

        width: 440
        title: "Apply current display setup?"
        modal: true
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Item {
            implicitWidth: 400
            implicitHeight: applyCurrentMessage.implicitHeight + 20

            ThemedText {
                id: applyCurrentMessage

                anchors.fill: parent
                anchors.margins: 10
                text: "The selected resolution, position, and scale will be applied now. You will have 15 seconds to confirm—otherwise Veyra automatically restores your previous display setup."
                wrapMode: Text.WordWrap
                color: Tokens.textPrimary
            }
        }
        onAccepted: root.commitApplyAndSaveMonitors()
    }

    Dialog {
        id: confirmDisplayDialog

        width: 440
        title: "Keep these display settings?"
        modal: true
        closePolicy: Popup.NoAutoClose
        standardButtons: Dialog.Ok | Dialog.Cancel
        contentItem: Item {
            implicitWidth: 400
            implicitHeight: confirmMsg.implicitHeight + 20

            ThemedText {
                id: confirmMsg

                anchors.fill: parent
                anchors.margins: 10
                text: "Click OK to keep your new display setup, or Cancel to revert immediately.\n\nAutomatically reverting in " + root.revertSecondsLeft + " second(s)…"
                wrapMode: Text.WordWrap
                color: Tokens.textPrimary
            }
        }
        onAccepted: root.confirmAppliedMonitors()
        onRejected: root.revertAppliedMonitors()
    }

    Timer {
        id: revertCountdownTimer

        interval: 1000
        repeat: true
        onTriggered: {
            if (root.revertSecondsLeft <= 1) {
                root.revertAppliedMonitors();
            } else {
                root.revertSecondsLeft -= 1;
            }
        }
    }

    Process {
        id: monitorReadProc

        command: ["hyprctl", "monitors", "-j"]
        stdout: StdioCollector { id: monitorReadOutput }
        onExited: (code) => {
            if (code !== 0) {
                root.monitorStatus = "Could not read monitors. Is Hyprland running?";
                return;
            }
            try {
                const found = JSON.parse(monitorReadOutput.text || "[]");
                root.pendingMonitors = found.map((monitor) => {
                    const modes = Array.isArray(monitor.availableModes) ? monitor.availableModes : [];
                    const rate = Number(monitor.refreshRate || 60).toFixed(2);
                    const currentMode = Number(monitor.width) + "x" + Number(monitor.height) + "@" + rate + "Hz";
                    return {
                        output: String(monitor.name || ""),
                        description: [monitor.make, monitor.model].filter(Boolean).join(" "),
                        mode: modes.indexOf(currentMode) >= 0 ? currentMode : "preferred",
                        currentMode: currentMode,
                        availableModes: modes,
                        position: String(monitor.x || 0) + "x" + String(monitor.y || 0),
                        scale: Number(monitor.scale || 1),
                        transform: Number(monitor.transform || 0),
                        vrr: monitor.vrr ? 1 : 0
                    };
                });
                let focused = found.findIndex((monitor) => !!monitor.focused);
                root.selectedMonitorIndex = focused >= 0 ? focused : 0;
                root.syncMonitorPositionField();
                root.monitorStatus = root.pendingMonitors.length
                    ? "Detected " + root.pendingMonitors.length + " connected display(s)."
                    : "No connected displays found.";
            } catch (error) {
                root.monitorStatus = "Could not parse monitor information: " + error;
            }
        }
    }

    Process {
        id: saveMonitorProc

        stdinEnabled: true
        stdout: StdioCollector { id: saveMonitorOutput }
        stderr: StdioCollector { id: saveMonitorError }
        onExited: (code) => {
            try {
                const result = JSON.parse(saveMonitorOutput.text || "{}");
                root.monitorStatus = result.message || (code === 0 ? "Monitor settings saved." : "Could not save monitor settings.");
            } catch (error) {
                root.monitorStatus = "Could not read the display manager result.";
            }
            if (code !== 0) {
                const detail = saveMonitorError.text.trim();
                root.monitorStatus = "Display update failed: " + root.monitorStatus
                    + (detail ? " — " + detail : "");
            } else {
                root.revertSecondsLeft = 15;
                confirmDisplayDialog.open();
                revertCountdownTimer.restart();
            }
        }
    }

    Process {
        id: confirmMonitorProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "confirm-monitors"]
        onExited: (code) => {
            if (code === 0) {
                root.monitorStatus = "Display settings confirmed and saved.";
                root.refreshMonitors();
            }
        }
    }

    Process {
        id: revertMonitorProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "revert-monitors"]
        stdout: StdioCollector { id: revertMonitorOutput }
        onExited: (code) => {
            try {
                const result = JSON.parse(revertMonitorOutput.text || "{}");
                root.monitorStatus = result.message || "Reverted display settings.";
            } catch (error) {
                root.monitorStatus = "Reverted display settings.";
            }
            root.refreshMonitors();
        }
    }

    Process {
        id: sessionReadProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "read-session"]
        stdout: StdioCollector { id: sessionReadOutput }
        onExited: (code) => {
            if (code !== 0)
                return;
            try {
                const data = JSON.parse(sessionReadOutput.text || "{}");
                if (Array.isArray(data.gpus))
                    root.detectedGpus = data.gpus;
                if (typeof data.gpuProfile === "string")
                    root.sessionGpuProfile = data.gpuProfile;
                if (data.useUwsm !== undefined)
                    root.sessionUseUwsm = Boolean(data.useUwsm);
                if (data.noHardwareCursors !== undefined)
                    root.sessionNoHardwareCursors = Boolean(data.noHardwareCursors);
                if (typeof data.primaryMonitor === "string")
                    root.sessionPrimaryMonitor = data.primaryMonitor;
                if (data.persistentWorkspaces !== undefined)
                    root.sessionPersistentWorkspaces = Number(data.persistentWorkspaces);
            } catch (error) {
            }
        }
    }

    Process {
        id: sessionSaveProc

        stdinEnabled: true
        stdout: StdioCollector { id: sessionSaveOutput }
        onExited: (code) => {
            try {
                const result = JSON.parse(sessionSaveOutput.text || "{}");
                root.sessionStatus = result.message || (code === 0 ? "Session settings saved." : "Could not save session settings.");
            } catch (error) {
                root.sessionStatus = code === 0 ? "Session settings saved." : "Could not save session settings.";
            }
        }
    }

    Process {
        id: clientsReadProc

        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector { id: clientsReadOutput }
        onExited: (code) => {
            if (code !== 0) {
                root.openClients = [];
                root.openClientKeys = [];
                root.openClientTextMap = ({});
                root.selectedClientIndex = -1;
                return;
            }
            try {
                const raw = JSON.parse(clientsReadOutput.text || "[]");
                const filtered = [];
                const seen = {};
                for (let i = 0; i < raw.length; i++) {
                    const item = raw[i];
                    if (!item || item.mapped === false)
                        continue;
                    const cls = String(item["class"] || "").trim();
                    const title = String(item.title || "").trim();
                    if (!cls && !title)
                        continue;
                    const wsName = item.workspace && item.workspace.name ? String(item.workspace.name).trim() : "";
                    const dedupKey = cls + "\n" + title;
                    if (seen[dedupKey])
                        continue;
                    seen[dedupKey] = true;
                    filtered.push({
                        "class": cls,
                        "title": title,
                        "workspaceName": wsName
                    });
                }
                filtered.sort((a, b) => {
                    const ac = (a["class"] || a.title).toLowerCase();
                    const bc = (b["class"] || b.title).toLowerCase();
                    if (ac !== bc)
                        return ac < bc ? -1 : 1;
                    const at = a.title.toLowerCase();
                    const bt = b.title.toLowerCase();
                    return at < bt ? -1 : (at > bt ? 1 : 0);
                });
                const keys = [];
                const map = {};
                for (let i = 0; i < filtered.length; i++) {
                    const c = filtered[i];
                    const cls = c["class"];
                    let shortTitle = c.title;
                    if (shortTitle.length > 22)
                        shortTitle = shortTitle.slice(0, 21) + "…";
                    let label = cls || shortTitle;
                    if (cls && shortTitle && shortTitle.toLowerCase() !== cls.toLowerCase())
                        label += " — " + shortTitle;
                    if (c.workspaceName)
                        label += " (WS " + c.workspaceName + ")";
                    const k = String(i);
                    keys.push(k);
                    map[k] = label;
                }
                root.openClients = filtered;
                root.openClientTextMap = map;
                root.openClientKeys = keys;
                root.selectedClientIndex = -1;
            } catch (error) {
                root.openClients = [];
                root.openClientKeys = [];
                root.openClientTextMap = ({});
                root.selectedClientIndex = -1;
            }
        }
    }

    Process {
        id: rulesReadProc

        command: ["python3", Quickshell.shellDir + "/Scripts/system/manage_hypr_desktop.py", "list-rules"]
        stdout: StdioCollector { id: rulesReadOutput }
        onExited: (code) => {
            if (code !== 0)
                return;
            try { root.customRules = JSON.parse(rulesReadOutput.text || "[]"); }
            catch (error) { root.rulesStatus = "Could not load saved rules."; }
        }
    }

    Process {
        id: saveRulesProc

        stdinEnabled: true
        stdout: StdioCollector { id: saveRulesOutput }
        onExited: (code) => {
            try {
                const result = JSON.parse(saveRulesOutput.text || "{}");
                root.rulesStatus = result.message || (code === 0 ? "Rules saved." : "Could not save rules.");
            } catch (error) {
                root.rulesStatus = "Could not read the window-rules result.";
            }
        }
    }
}
