import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Windows
import qs.Modules.KeybindsCheatSheet.Components

AppWindow {
    id: root

    property var hyprlandData: []
    property string searchText: ""
    property string selectedCategory: "All"
    property string filterMode: "all" // "all" | "custom" | "modified" | "disabled"
    property bool allCollapsed: false
    property string pendingDeleteId: ""
    property string pendingDeleteName: ""
    property string managerAction: ""
    property string statusBannerText: ""
    property bool statusBannerError: false
    readonly property alias searchField: sidebar.searchField

    property var categories: {
        let cats = ["All"];
        for (let i = 0; i < hyprlandData.length; i++) {
            if (cats.indexOf(hyprlandData[i].section) === -1)
                cats.push(hyprlandData[i].section);
        }
        return cats;
    }

    readonly property var bindStats: {
        let total = 0;
        let custom = 0;
        let modified = 0;
        let disabled = 0;
        for (let i = 0; i < hyprlandData.length; i++) {
            const binds = hyprlandData[i].binds || [];
            for (let j = 0; j < binds.length; j++) {
                const b = binds[j];
                if (b.is_subheader)
                    continue;
                total++;
                if (b.custom)
                    custom++;
                if (b.modified)
                    modified++;
                if (b.disabled)
                    disabled++;
            }
        }
        return {
            total: total,
            active: Math.max(0, total - disabled),
            custom: custom,
            modified: modified,
            disabled: disabled
        };
    }

    readonly property int totalKeybinds: bindStats.total
    readonly property int activeKeybinds: bindStats.active
    readonly property int customKeybinds: bindStats.custom
    readonly property int modifiedKeybinds: bindStats.modified
    readonly property int disabledKeybinds: bindStats.disabled

    property var computedBinds: {
        if (hyprlandData.length === 0)
            return [];

        let matches = [];
        let lowerSearch = searchText.trim().toLowerCase();
        let flatFiltering = (lowerSearch !== "" || filterMode !== "all");

        for (let i = 0; i < hyprlandData.length; i++) {
            let cat = hyprlandData[i];
            if (selectedCategory !== "All" && cat.section !== selectedCategory)
                continue;

            let hasAddedSectionHeader = false;
            let pendingSubheader = null;

            for (let j = 0; j < cat.binds.length; j++) {
                let bind = cat.binds[j];
                if (bind.is_subheader) {
                    if (!flatFiltering)
                        pendingSubheader = bind.name;
                    continue;
                }

                if (filterMode === "custom" && !bind.custom)
                    continue;
                if (filterMode === "modified" && !bind.modified)
                    continue;
                if (filterMode === "disabled" && !bind.disabled)
                    continue;

                if (lowerSearch !== "") {
                    let matchDesc = bind.desc && bind.desc.toLowerCase().indexOf(lowerSearch) !== -1;
                    let matchCombo = bind.rawCombo && bind.rawCombo.toLowerCase().indexOf(lowerSearch) !== -1;
                    let matchDefault = bind.defaultCombo && bind.defaultCombo.toLowerCase().indexOf(lowerSearch) !== -1;
                    let matchCmd = bind.command && bind.command.toLowerCase().indexOf(lowerSearch) !== -1;
                    let matchKey = false;
                    for (let k = 0; k < bind.uiElements.length; k++) {
                        if (bind.uiElements[k].isKey && bind.uiElements[k].text.toLowerCase().indexOf(lowerSearch) !== -1) {
                            matchKey = true;
                            break;
                        }
                    }
                    if (!matchDesc && !matchCombo && !matchDefault && !matchCmd && !matchKey)
                        continue;
                }

                if (flatFiltering) {
                    if (!hasAddedSectionHeader) {
                        matches.push({
                            "is_subheader": true,
                            "name": cat.section,
                            "uiElements": [],
                            "desc": ""
                        });
                        hasAddedSectionHeader = true;
                    }
                } else if (pendingSubheader !== null) {
                    matches.push({
                        "is_subheader": true,
                        "name": pendingSubheader,
                        "uiElements": [],
                        "desc": ""
                    });
                    pendingSubheader = null;
                }

                matches.push(bind);
            }
        }
        return matches;
    }

    property var displayedBinds: []

    readonly property int visibleBindCount: {
        let count = 0;
        for (let i = 0; i < displayedBinds.length; i++) {
            if (!displayedBinds[i].is_subheader)
                count++;
        }
        return count;
    }

    function selectCategory(cat) {
        if (root.selectedCategory === cat)
            return;

        root.allCollapsed = false;
        let prevIdx = root.categories.indexOf(root.selectedCategory);
        let nextIdx = root.categories.indexOf(cat);
        let dir = (prevIdx !== -1 && nextIdx !== -1) ? (nextIdx > prevIdx ? 1 : -1) : 1;
        if (typeof pageTransition !== "undefined" && pageTransition) {
            pageTransition.triggerTransition(dir, function() {
                root.selectedCategory = cat;
            });
        } else {
            root.selectedCategory = cat;
        }
    }

    function toggleAllGroups() {
        root.allCollapsed = !root.allCollapsed;
        bindsList.setAllCollapsed(root.allCollapsed);
    }

    function categoryBindCount(catName) {
        for (let i = 0; i < hyprlandData.length; i++) {
            if (hyprlandData[i].section === catName)
                return hyprlandData[i].bindCount || 0;
        }
        return 0;
    }

    function categoryIcon(sectionName) {
        let s = (sectionName || "").toLowerCase();
        if (s.indexOf("workspace") !== -1)
            return "pixel-apps";
        if (s.indexOf("navigation") !== -1)
            return "pixel-cursor";
        if (s.indexOf("zoom") !== -1)
            return "pixel-search";
        if (s.indexOf("window") !== -1)
            return "pixel-window";
        if (s.indexOf("app") !== -1 || s.indexOf("launcher") !== -1)
            return "pixel-rocket";
        if (s.indexOf("media") !== -1 || s.indexOf("audio") !== -1 || s.indexOf("music") !== -1)
            return "pixel-music";
        if (s.indexOf("volume") !== -1)
            return "pixel-volume";
        if (s.indexOf("system") !== -1 || s.indexOf("session") !== -1 || s.indexOf("power") !== -1)
            return "pixel-power";
        if (s.indexOf("mouse") !== -1 || s.indexOf("touchpad") !== -1)
            return "pixel-cursor";
        if (s.indexOf("capture") !== -1 || s.indexOf("screen") !== -1)
            return "pixel-camera";
        if (s.indexOf("clipboard") !== -1)
            return "pixel-copy";
        if (s.indexOf("quickshell") !== -1)
            return "pixel-layers";
        if (s.indexOf("my shortcut") !== -1)
            return "pixel-sliders";
        if (s.indexOf("special") !== -1 || s.indexOf("utility") !== -1)
            return "pixel-sparkles";
        return "pixel-keyboard";
    }

    function clearStatusBanner() {
        statusBannerText = "";
        statusBannerError = false;
        bannerHideTimer.stop();
    }

    function showStatusBanner(text, isError) {
        statusBannerText = text;
        statusBannerError = Boolean(isError);
        if (isError)
            bannerHideTimer.stop();
        else
            bannerHideTimer.restart();
    }

    function loadKeybinds() {
        hyprProc.running = false;
        hyprProc.running = true;
    }

    function normalizeCombo(combo) {
        const modOrder = ["SUPER", "CTRL", "ALT", "SHIFT"];
        const aliases = {
            "SUPER": "SUPER", "META": "SUPER", "WIN": "SUPER", "MOD": "SUPER",
            "CTRL": "CTRL", "CONTROL": "CTRL", "ALT": "ALT", "SHIFT": "SHIFT"
        };
        const parts = String(combo || "").split("+").map((p) => p.trim()).filter((p) => p !== "");
        if (parts.length === 0)
            return "";
        const modSet = {};
        for (let i = 0; i < parts.length - 1; i++) {
            const mapped = aliases[parts[i].toUpperCase()];
            if (mapped)
                modSet[mapped] = true;
            else
                modSet[parts[i].toUpperCase()] = true;
        }
        const ordered = [];
        for (let i = 0; i < modOrder.length; i++) {
            if (modSet[modOrder[i]])
                ordered.push(modOrder[i]);
        }
        let key = parts[parts.length - 1].toLowerCase();
        if (key === "enter")
            key = "return";
        else if (key === "esc")
            key = "escape";
        ordered.push(key);
        return ordered.join("+");
    }

    function comboConflict(combo, ignoredId, ignoredCanonicalDefault) {
        let normalized = normalizeCombo(combo);
        if (!normalized)
            return null;
        for (let i = 0; i < hyprlandData.length; i++) {
            let section = hyprlandData[i];
            for (let j = 0; j < section.binds.length; j++) {
                let bind = section.binds[j];
                if (bind.is_subheader || bind.disabled)
                    continue;
                if (bind.custom && ignoredId && bind.id === ignoredId)
                    continue;
                if (!bind.custom && ignoredCanonicalDefault && bind.canonicalDefault === ignoredCanonicalDefault)
                    continue;
                let existing = bind.rawCombo || bind.defaultCombo || (bind.keys ? bind.keys.join(" + ") : "");
                if (existing && normalizeCombo(existing) === normalized)
                    return bind;
            }
        }
        return null;
    }

    function openNewShortcut() {
        const defaultCat = (root.selectedCategory !== "All" && ["Applications", "Windows", "Workspaces", "System", "Quickshell", "My Shortcuts"].indexOf(root.selectedCategory) !== -1)
            ? root.selectedCategory
            : "My Shortcuts";
        shortcutEditor.openNew(defaultCat);
    }

    function editShortcut(data) {
        if (data && data.editable !== false)
            shortcutEditor.openForEdit(data);
    }

    function requestDeleteShortcut(data) {
        if (!data || !data.custom || !data.id)
            return;
        pendingDeleteId = data.id;
        pendingDeleteName = data.desc || "this shortcut";
        deleteDialog.open();
    }

    function requestResetAll() {
        resetAllDialog.open();
    }

    function runManager(action, args) {
        managerAction = action;
        managerProc.command = ["python3", Quickshell.shellDir + "/Modules/KeybindsCheatSheet/scripts/keybind_manager.py", action].concat(args || []);
        managerProc.running = false;
        managerProc.running = true;
    }

    function saveShortcut(data) {
        let conflict = comboConflict(data.combo, data.id || "", "");
        if (conflict) {
            shortcutEditor.errorMessage = "That key combination is already assigned to: " + (conflict.desc || "another shortcut") + ".";
            return;
        }
        shortcutEditor.errorMessage = "";
        runManager("save", [JSON.stringify(data)]);
    }

    function saveBuiltinOverride(data) {
        if (!data.disabled) {
            let conflict = comboConflict(data.combo, "", shortcutEditor.canonicalDefault || "");
            if (conflict) {
                shortcutEditor.errorMessage = "That key combination is already assigned to: " + (conflict.desc || "another shortcut") + ".";
                return;
            }
        }
        shortcutEditor.errorMessage = "";
        runManager("override", [JSON.stringify(data)]);
    }

    function toggleBuiltinDisabled(data) {
        if (!data || data.custom || !data.defaultCombo)
            return;
        runManager("toggle-builtin", [JSON.stringify({
            defaultCombo: data.defaultCombo,
            disabled: !data.disabled
        })]);
    }

    function resetBuiltin(defaultCombo) {
        if (!defaultCombo)
            return;
        runManager("reset-builtin", [defaultCombo]);
    }

    function resetAllOverrides() {
        runManager("reset-all", []);
    }

    function deleteShortcut(entryId) {
        if (!entryId)
            return;
        runManager("delete", [entryId]);
    }

    function reloadHyprland() {
        reloadProc.running = false;
        reloadProc.running = true;
    }

    function processKeybindData(rawData) {
        let processed = [];
        for (let i = 0; i < rawData.length; i++) {
            let section = rawData[i];
            let newBinds = [];
            let bindCount = 0;
            let customHeaderAdded = false;
            for (let j = 0; j < section.binds.length; j++) {
                let bind = section.binds[j];
                if (bind.is_subheader) {
                    newBinds.push({
                        "is_subheader": true,
                        "name": bind.name,
                        "uiElements": [],
                        "desc": ""
                    });
                    continue;
                }
                if (bind.custom && !customHeaderAdded && section.section !== "My Shortcuts") {
                    newBinds.push({
                        "is_subheader": true,
                        "name": "Your Shortcuts",
                        "uiElements": [],
                        "desc": ""
                    });
                    customHeaderAdded = true;
                }
                bindCount++;
                let keys = bind.keys || [];
                let result = [];
                if (bind.editable === false && keys.length === 3 && keys[1] === "1" && keys[2] === "0") {
                    result = [
                        { "text": keys[0], "isKey": true },
                        { "text": "+", "isKey": false },
                        { "text": "1", "isKey": true },
                        { "text": "..", "isKey": false },
                        { "text": "0", "isKey": true }
                    ];
                } else {
                    for (let k = 0; k < keys.length; k++) {
                        result.push({ "text": keys[k], "isKey": true });
                        if (k < keys.length - 1)
                            result.push({ "text": "+", "isKey": false });
                    }
                }
                newBinds.push({
                    "uiElements": result,
                    "defaultKeys": bind.defaultKeys || [],
                    "desc": bind.desc || "",
                    "custom": bind.custom === true,
                    "editable": bind.editable !== false,
                    "modified": bind.modified === true,
                    "disabled": bind.disabled === true,
                    "id": bind.id || "",
                    "rawCombo": bind.combo || "",
                    "defaultCombo": bind.defaultCombo || "",
                    "canonicalDefault": bind.canonicalDefault || "",
                    "defaultCommand": bind.defaultCommand || "",
                    "customCommand": bind.customCommand || "",
                    "command": bind.command || "",
                    "category": bind.category || section.section
                });
            }
            processed.push({
                "section": section.section,
                "binds": newBinds,
                "bindCount": bindCount
            });
        }
        return processed;
    }

    onComputedBindsChanged: {
        root.displayedBinds = root.computedBinds;
    }

    implicitWidth: 1180
    implicitHeight: 760
    minimumSize: Qt.size(900, 600)
    maximumSize: Qt.size(1480, 920)
    widgetId: "veyra_keybinds"
    windowTitle: "Veyra Keybinds Manager"
    contentPadding: 0

    onIsOpenChanged: {
        if (isOpen) {
            clearStatusBanner();
            root.loadKeybinds();
        }
    }

    onWindowReadyForFocus: {
        if (!shortcutEditor.visible)
            searchField.textField.forceActiveFocus();
    }

    Shortcut {
        sequence: "/"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: {
            if (!searchField.textField.activeFocus) {
                searchField.textField.forceActiveFocus();
                searchField.textField.selectAll();
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+K"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: {
            searchField.textField.forceActiveFocus();
            searchField.textField.selectAll();
        }
    }

    Shortcut {
        sequence: "Ctrl+F"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: {
            searchField.textField.forceActiveFocus();
            searchField.textField.selectAll();
        }
    }

    Shortcut {
        sequence: "Ctrl+N"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: root.openNewShortcut()
    }

    Shortcut {
        sequence: "Ctrl+Tab"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: {
            let cats = root.categories;
            if (cats.length === 0)
                return;
            let idx = cats.indexOf(root.selectedCategory);
            if (idx === -1)
                idx = 0;
            root.selectCategory(cats[(idx + 1) % cats.length]);
        }
    }

    Shortcut {
        sequence: "Ctrl+Shift+Tab"
        enabled: root.isOpen && !shortcutEditor.visible && !deleteDialog.visible && !resetAllDialog.visible
        onActivated: {
            let cats = root.categories;
            if (cats.length === 0)
                return;
            let idx = cats.indexOf(root.selectedCategory);
            if (idx === -1)
                idx = 0;
            root.selectCategory(cats[(idx - 1 + cats.length) % cats.length]);
        }
    }

    Timer {
        id: bannerHideTimer
        interval: 4500
        repeat: false
        onTriggered: root.clearStatusBanner()
    }

    Process {
        id: hyprProc

        command: ["python3", Quickshell.shellDir + "/Modules/KeybindsCheatSheet/scripts/parse_keybinds.py"]
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    let rawData = JSON.parse(hyprOutput.text);
                    root.hyprlandData = processKeybindData(rawData);
                } catch (e) {
                    console.error("Error parsing Hyprland keybinds: " + e);
                }
            }
        }

        stdout: StdioCollector { id: hyprOutput }
    }

    Process {
        id: reloadProc

        command: ["hyprctl", "reload"]
        stderr: StdioCollector { id: reloadErrCollector }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                root.showStatusBanner("Reloaded Hyprland configuration.", false);
                root.loadKeybinds();
            } else {
                const err = reloadErrCollector.text.trim();
                root.showStatusBanner(err !== "" ? ("Hyprland reload failed: " + err) : "Hyprland reload failed.", true);
            }
        }
    }

    Process {
        id: managerProc

        stdout: StdioCollector { id: managerStdout }
        stderr: StdioCollector { id: managerError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                if (managerAction === "save" || managerAction === "override" || managerAction === "reset-builtin")
                    shortcutEditor.close();
                else if (managerAction === "delete")
                    deleteDialog.close();
                else if (managerAction === "reset-all")
                    resetAllDialog.close();

                let info = {};
                try {
                    info = JSON.parse(managerStdout.text.trim() || "{}");
                } catch (e) {}

                const cfgErrs = Array.isArray(info.configErrors) ? info.configErrors : [];
                if (cfgErrs.length > 0) {
                    root.showStatusBanner("Saved, but Hyprland reported config errors: " + cfgErrs.join(" | "), true);
                } else {
                    const verbMap = {
                        "save": "Shortcut saved",
                        "override": "Shortcut updated",
                        "toggle-builtin": "Shortcut status updated",
                        "reset-builtin": "Shortcut reset to default",
                        "reset-all": "All overrides reset",
                        "delete": "Custom shortcut deleted"
                    };
                    const verb = verbMap[managerAction] || "Saved";
                    root.showStatusBanner(info.reloaded ? (verb + " & reloaded Hyprland.") : (verb + "."), false);
                }
                root.loadKeybinds();
            } else {
                let message = managerError.text.trim() || "Could not update shortcut.";
                if (managerAction === "save" || managerAction === "override" || managerAction === "reset-builtin")
                    shortcutEditor.errorMessage = message;
                else
                    root.showStatusBanner(message, true);
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true
        spacing: 0

        KeybindsSidebar {
            id: sidebar
            keybindsRoot: root
        }

        // Content Area
        ColumnLayout {
            id: contentContainer

            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0

            KeybindsHeader {
                id: keybindsHeader
                keybindsRoot: root
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                PageTransitionView {
                    id: pageTransition
                    anchors.fill: parent

                    KeybindsList {
                        id: bindsList
                        anchors.fill: parent
                        keybindsRoot: root
                        currentBinds: root.displayedBinds
                        onEditRequested: (data) => root.editShortcut(data)
                        onDeleteRequested: (data) => root.requestDeleteShortcut(data)
                        onToggleDisabledRequested: (data) => root.toggleBuiltinDisabled(data)
                        onResetRequested: (data) => root.resetBuiltin(data.defaultCombo)
                    }
                }
            }
        }
    }

    KeybindEditorDialog {
        id: shortcutEditor
        keybindsRoot: root
        onSaveCustomRequested: (data) => root.saveShortcut(data)
        onSaveBuiltinRequested: (data) => root.saveBuiltinOverride(data)
        onResetBuiltinRequested: (defaultCombo) => root.resetBuiltin(defaultCombo)
        onDeleteCustomRequested: (data) => root.requestDeleteShortcut(data)
    }

    Dialog {
        id: deleteDialog

        modal: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(420, root.width - 40)
        padding: Constants.sizeLg
        standardButtons: Dialog.NoButton
        header: Item {}

        background: Item {
            Rectangle {
                x: Tokens.cardShadowOffset
                y: Tokens.cardShadowOffset
                width: Math.max(0, parent.width - Tokens.cardShadowOffset)
                height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                radius: Tokens.radiusLg
                color: Tokens.cardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: Tokens.cardShadowOffset
                anchors.bottomMargin: Tokens.cardShadowOffset
                color: Tokens.surface0
                radius: Tokens.radiusLg
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive
            }
        }

        contentItem: ColumnLayout {
            spacing: Constants.sizeMd

            ThemedText {
                text: "Remove custom shortcut?"
                customSize: Constants.sizeLg
                font.weight: Font.Bold
                color: Theme.fg
                Layout.fillWidth: true
            }

            ThemedText {
                text: "Remove ‘" + root.pendingDeleteName + "’? This removes the custom shortcut and reloads Hyprland."
                color: Theme.muted
                customSize: Constants.sizeSm
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                Item { Layout.fillWidth: true }

                VeyraButton {
                    text: "Cancel"
                    onClicked: deleteDialog.reject()
                }

                VeyraButton {
                    text: "Remove"
                    variant: "primary"
                    onClicked: root.deleteShortcut(root.pendingDeleteId)
                }
            }
        }
    }

    Dialog {
        id: resetAllDialog

        modal: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(420, root.width - 40)
        padding: Constants.sizeLg
        standardButtons: Dialog.NoButton
        header: Item {}

        background: Item {
            Rectangle {
                x: Tokens.cardShadowOffset
                y: Tokens.cardShadowOffset
                width: Math.max(0, parent.width - Tokens.cardShadowOffset)
                height: Math.max(0, parent.height - Tokens.cardShadowOffset)
                radius: Tokens.radiusLg
                color: Tokens.cardShadowColor
            }

            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: Tokens.cardShadowOffset
                anchors.bottomMargin: Tokens.cardShadowOffset
                color: Tokens.surface0
                radius: Tokens.radiusLg
                border.width: Tokens.outlineWidth
                border.color: Tokens.outlineActive
            }
        }

        contentItem: ColumnLayout {
            spacing: Constants.sizeMd

            ThemedText {
                text: "Reset all built-in overrides?"
                customSize: Constants.sizeLg
                font.weight: Font.Bold
                color: Theme.fg
                Layout.fillWidth: true
            }

            ThemedText {
                text: "Restore all " + root.modifiedKeybinds + " rebound, overridden, or disabled built-in shortcuts back to defaults? Custom shortcuts you added will be kept."
                color: Theme.muted
                customSize: Constants.sizeSm
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                Item { Layout.fillWidth: true }

                VeyraButton {
                    text: "Cancel"
                    onClicked: resetAllDialog.reject()
                }

                VeyraButton {
                    text: "Reset Overrides"
                    variant: "primary"
                    onClicked: root.resetAllOverrides()
                }
            }
        }
    }
}
