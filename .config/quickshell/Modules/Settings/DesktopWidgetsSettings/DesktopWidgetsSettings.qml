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

    pageTitle: "Desktop Widgets"
    pageDescription: "Place, scale, and manage drop-in desktop canvas widgets under ~/.local/share/veyra/plugins/desktop/."
    pageIcon: "pixel-layers"

    property string selectedScreen: DesktopWidgetRegistry.defaultScreenName()
    property var catalogPlugins: []
    property bool catalogLoaded: false
    property bool catalogLoading: false
    property string catalogError: ""
    property string catalogBusyPluginId: ""
    property string catalogBusyAction: ""
    property string catalogActionNote: ""

    property bool _fetchExited: false
    property int _fetchExitCode: -1
    property bool _fetchStdoutDone: false
    property string _fetchStdoutText: ""
    property string _fetchStderrText: ""
    property bool _fetchDone: false

    property bool _actExited: false
    property int _actExitCode: -1
    property bool _actStdoutDone: false
    property string _actStdoutText: ""
    property string _actStderrText: ""
    property bool _actDone: false

    readonly property var screenNames: {
        const screens = Quickshell.screens || [];
        const names = [];
        for (let i = 0; i < screens.length; i++) {
            const name = screens[i] && screens[i].name ? String(screens[i].name) : "";
            if (name !== "")
                names.push(name);
        }
        return names.length > 0 ? names : ["default"];
    }

    readonly property var activeInstances: {
        const _rev = DesktopWidgetRegistry.revision;
        return DesktopWidgetRegistry.widgetsForScreen(root.selectedScreen).slice();
    }

    readonly property int totalInstances: {
        const _rev = DesktopWidgetRegistry.revision;
        return DesktopWidgetRegistry.totalWidgetCount + (_rev * 0);
    }

    function pluginLabel(pluginId) {
        const meta = PluginService.findDesktopWidget(pluginId);
        return (meta && meta.name) ? String(meta.name) : String(pluginId || "Unknown");
    }

    function openPluginsFolder() {
        openFolderProc.running = false;
        openFolderProc.running = true;
    }

    function fetchCatalog() {
        if (root.catalogLoading || root.catalogBusyPluginId !== "" || catalogFetchProc.running || catalogActionProc.running)
            return;
        root._fetchExited = false;
        root._fetchExitCode = -1;
        root._fetchStdoutDone = false;
        root._fetchStdoutText = "";
        root._fetchStderrText = "";
        root._fetchDone = false;
        root.catalogLoading = true;
        root.catalogError = "";
        root.catalogActionNote = "";
        catalogFetchGraceTimer.stop();
        catalogFetchTimeoutTimer.restart();
        catalogFetchProc.running = true;
    }

    function _tryFinishCatalogFetch() {
        if (root._fetchExited && root._fetchStdoutDone) {
            root._finishCatalogFetch();
            return true;
        }
        return false;
    }

    function _finishCatalogFetch() {
        if (root._fetchDone)
            return;
        root._fetchDone = true;
        catalogFetchGraceTimer.stop();
        catalogFetchTimeoutTimer.stop();
        const outText = String(root._fetchStdoutText || catalogFetchOut.text || "").trim();
        const errText = String(root._fetchStderrText || catalogFetchErr.text || "").trim();
        try {
            if (outText === "")
                throw new Error(errText || ("Empty response from plugin_catalog.py (exit " + root._fetchExitCode + ")"));
            const parsed = JSON.parse(outText);
            if (root._fetchExitCode === 0 && parsed && parsed.ok === true && Array.isArray(parsed.plugins)) {
                root.catalogPlugins = parsed.plugins;
                root.catalogLoaded = true;
                root.catalogError = "";
            } else {
                const msg = (parsed && parsed.error ? String(parsed.error).trim() : "")
                    || errText
                    || ("plugin_catalog.py exited with " + root._fetchExitCode);
                root.catalogError = msg;
                console.warn("Veyra plugin catalog fetch failed:", msg);
            }
        } catch (err) {
            const msg = errText || ("Could not parse catalog response: " + err);
            root.catalogError = msg;
            console.warn("Veyra plugin catalog fetch error:", msg);
        }
        root.catalogLoading = false;
    }

    function runCatalogAction(action, pluginId) {
        if (root.catalogLoading || root.catalogBusyPluginId !== "" || catalogActionProc.running || catalogFetchProc.running)
            return;
        const pid = String(pluginId || "");
        if (pid === "")
            return;
        const subcmd = action === "uninstall" ? "uninstall" : "install";
        root._actExited = false;
        root._actExitCode = -1;
        root._actStdoutDone = false;
        root._actStdoutText = "";
        root._actStderrText = "";
        root._actDone = false;
        root.catalogBusyPluginId = pid;
        root.catalogBusyAction = String(action || subcmd);
        root.catalogError = "";
        root.catalogActionNote = "";
        catalogActionGraceTimer.stop();
        catalogActionTimeoutTimer.restart();
        if (subcmd === "install") {
            catalogActionProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/plugin_catalog.py",
                "--data-dir",
                XdgPaths.dataDir,
                "--timeout",
                "10",
                "install",
                pid
            ];
        } else {
            catalogActionProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/plugin_catalog.py",
                "--data-dir",
                XdgPaths.dataDir,
                "uninstall",
                pid
            ];
        }
        catalogActionProc.running = true;
    }

    function _tryFinishCatalogAction() {
        if (root._actExited && root._actStdoutDone) {
            root._finishCatalogAction();
            return true;
        }
        return false;
    }

    function _finishCatalogAction() {
        if (root._actDone)
            return;
        root._actDone = true;
        catalogActionGraceTimer.stop();
        catalogActionTimeoutTimer.stop();
        const pid = root.catalogBusyPluginId;
        const act = root.catalogBusyAction;
        const outText = String(root._actStdoutText || catalogActionOut.text || "").trim();
        const errText = String(root._actStderrText || catalogActionErr.text || "").trim();
        try {
            if (outText === "")
                throw new Error(errText || ("Empty response from plugin_catalog.py (exit " + root._actExitCode + ")"));
            const parsed = JSON.parse(outText);
            if (root._actExitCode === 0 && parsed && parsed.ok === true) {
                if (act === "uninstall")
                    DesktopWidgetRegistry.removeWidgetsByPlugin(pid);
                PluginService.reload();
                root.applyLocalCatalogStatus(pid, act);
                if (act === "uninstall")
                    root.catalogActionNote = "Uninstalled " + pid + ".";
                else if (act === "update")
                    root.catalogActionNote = "Updated " + pid + ".";
                else
                    root.catalogActionNote = "Installed " + pid + ".";
                root.catalogError = "";
            } else {
                const msg = (parsed && parsed.error ? String(parsed.error).trim() : "")
                    || errText
                    || ("plugin_catalog.py exited with " + root._actExitCode);
                root.catalogError = msg;
                console.warn("Veyra plugin catalog action failed:", act, pid, msg);
            }
        } catch (err) {
            const msg = errText || ("Could not parse catalog action output: " + err);
            root.catalogError = msg;
            console.warn("Veyra plugin catalog action error:", act, pid, msg);
        }
        root.catalogBusyPluginId = "";
        root.catalogBusyAction = "";
    }

    function applyLocalCatalogStatus(pluginId, action) {
        const next = [];
        for (let i = 0; i < root.catalogPlugins.length; i++) {
            const item = root.catalogPlugins[i];
            if (!item || item.id !== pluginId) {
                next.push(item);
                continue;
            }
            const copy = Object.assign({}, item);
            if (action === "uninstall") {
                copy.status = "available";
                copy.installedVersion = "";
            } else {
                copy.status = "installed";
                copy.installedVersion = String(item.version || "");
            }
            next.push(copy);
        }
        root.catalogPlugins = next;
    }

    Component.onCompleted: {
        if (root.screenNames.indexOf(root.selectedScreen) === -1 && root.screenNames.length > 0)
            root.selectedScreen = root.screenNames[0];
    }

    Process {
        id: openFolderProc

        command: [
            "bash",
            "-c",
            "mkdir -p \"$1\" && xdg-open \"$1\" >/dev/null 2>&1 &",
            "veyra-open-desktop-plugins",
            XdgPaths.dataDir + "/plugins/desktop"
        ]
    }

    Timer {
        id: catalogFetchGraceTimer

        interval: 80
        repeat: false
        onTriggered: root._finishCatalogFetch()
    }

    Timer {
        id: catalogFetchTimeoutTimer

        interval: 15000
        repeat: false
        running: root.catalogLoading
        onTriggered: {
            if (root._fetchDone)
                return;
            root._fetchDone = true;
            catalogFetchGraceTimer.stop();
            catalogFetchProc.running = false;
            root.catalogLoading = false;
            root.catalogError = "Catalog request timed out — check your internet connection and click Refresh.";
            console.warn("Veyra plugin catalog fetch timed out");
        }
    }

    Timer {
        id: catalogActionGraceTimer

        interval: 80
        repeat: false
        onTriggered: root._finishCatalogAction()
    }

    Timer {
        id: catalogActionTimeoutTimer

        interval: 30000
        repeat: false
        running: root.catalogBusyPluginId !== ""
        onTriggered: {
            if (root._actDone)
                return;
            root._actDone = true;
            catalogActionGraceTimer.stop();
            catalogActionProc.running = false;
            root.catalogBusyPluginId = "";
            root.catalogBusyAction = "";
            root.catalogError = "Catalog operation timed out — check your internet connection and try again.";
            console.warn("Veyra plugin catalog action timed out");
        }
    }

    Process {
        id: catalogFetchProc

        command: [
            "python3",
            Quickshell.shellDir + "/Scripts/system/plugin_catalog.py",
            "--data-dir",
            XdgPaths.dataDir,
            "--timeout",
            "6",
            "fetch"
        ]
        stdout: StdioCollector {
            id: catalogFetchOut

            onStreamFinished: {
                root._fetchStdoutText = text;
                root._fetchStdoutDone = true;
                root._tryFinishCatalogFetch();
            }
        }
        stderr: StdioCollector {
            id: catalogFetchErr

            onStreamFinished: {
                root._fetchStderrText = text;
            }
        }
        onExited: function(exitCode) {
            root._fetchExited = true;
            root._fetchExitCode = exitCode;
            if (!root._tryFinishCatalogFetch())
                catalogFetchGraceTimer.restart();
        }
        onRunningChanged: {
            if (!running && root.catalogLoading && !root._fetchExited)
                catalogFetchGraceTimer.restart();
        }
    }

    Process {
        id: catalogActionProc

        command: []
        stdout: StdioCollector {
            id: catalogActionOut

            onStreamFinished: {
                root._actStdoutText = text;
                root._actStdoutDone = true;
                root._tryFinishCatalogAction();
            }
        }
        stderr: StdioCollector {
            id: catalogActionErr

            onStreamFinished: {
                root._actStderrText = text;
            }
        }
        onExited: function(exitCode) {
            root._actExited = true;
            root._actExitCode = exitCode;
            if (!root._tryFinishCatalogAction())
                catalogActionGraceTimer.restart();
        }
        onRunningChanged: {
            if (!running && root.catalogBusyPluginId !== "" && !root._actExited)
                catalogActionGraceTimer.restart();
        }
    }

    SettingsBentoGrid {
        id: grid

        // Top KPI Bento Strip
        GridLayout {
            Layout.columnSpan: grid.columns
            Layout.fillWidth: true
            columns: width >= 660 ? 3 : 1
            columnSpacing: Tokens.spaceMd
            rowSpacing: Tokens.spaceMd

            BentoStatTile {
                icon: "pixel-cursor"
                label: "EDIT MODE"
                value: DesktopWidgetRegistry.editMode ? "Active" : "Locked"
                detail: DesktopWidgetRegistry.editMode
                    ? "Drag & scale on wallpaper"
                    : "Click-through desktop canvas"
                active: DesktopWidgetRegistry.editMode
                clickable: true
                onClicked: DesktopWidgetRegistry.editMode = !DesktopWidgetRegistry.editMode
            }

            BentoStatTile {
                icon: "pixel-layers"
                label: "ACTIVE INSTANCES"
                value: String(root.totalInstances)
                detail: root.totalInstances === 0
                    ? "Zero idle RAM / GPU cost"
                    : (root.activeInstances.length + " on " + root.selectedScreen)
                active: root.totalInstances > 0
            }

            BentoStatTile {
                icon: "pixel-apps"
                label: "DISCOVERED PLUGINS"
                value: String(PluginService.desktopWidgets.length)
                detail: PluginService.scanning ? "Scanning plugins…" : "Click to rescan folder"
                clickable: true
                onClicked: PluginService.refresh()
            }
        }

        // Canvas & Edit Mode Card
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Canvas & Edit Mode"
            icon: "pixel-layers"
            summary: DesktopWidgetRegistry.editMode ? "Editing" : "Locked"
            collapsible: false

            SettingToggle {
                label: "Desktop Edit Mode"
                description: "Reveal dashed outlines, drag handles, corner scaling, and right-click menus on the desktop layer."
                checked: DesktopWidgetRegistry.editMode
                defaultValue: false
                onToggled: (checked) => {
                    DesktopWidgetRegistry.editMode = checked;
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                ThemedText {
                    text: "Target Monitor"
                    customSize: Tokens.fontCaption
                    font.weight: Font.Bold
                    color: Tokens.textMuted
                }

                Flow {
                    Layout.fillWidth: true
                    spacing: Tokens.spaceXs

                    Repeater {
                        model: root.screenNames

                        delegate: VeyraButton {
                            required property string modelData

                            implicitHeight: 30
                            variant: root.selectedScreen === modelData ? "primary" : "secondary"
                            text: modelData
                            onClicked: root.selectedScreen = modelData
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                ThemedText {
                    Layout.fillWidth: true
                    text: "~/.local/share/veyra/plugins/desktop/"
                    customSize: Tokens.fontCaption
                    font.family: Tokens.displayFontFamily
                    color: Tokens.textMuted
                    elide: Text.ElideMiddle
                }

                VeyraButton {
                    implicitHeight: 34
                    text: "Open Plugins Folder"
                    onClicked: root.openPluginsFolder()
                }

                VeyraButton {
                    variant: "ghost"
                    implicitHeight: 34
                    text: "Rescan"
                    enabled: !PluginService.scanning
                    onClicked: PluginService.refresh()
                }
            }
        }

        // Scan error banner (if any manifest failed validation)
        BentoCard {
            Layout.columnSpan: grid.columns
            visible: PluginService.scanErrors.length > 0
            attention: true
            eyebrow: "PLUGIN SCAN"
            title: "Some plugin manifests could not be loaded"
            icon: "pixel-warning"

            Repeater {
                model: PluginService.scanErrors

                delegate: ThemedText {
                    required property string modelData

                    Layout.fillWidth: true
                    text: "• " + modelData
                    customSize: Tokens.fontCaption
                    color: Tokens.danger
                    wrapMode: Text.WordWrap
                }
            }
        }

        // Discovered Desktop Widgets Card
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Discovered Desktop Widgets"
            icon: "pixel-apps"
            summary: PluginService.desktopWidgets.length + " available"
            collapsible: false
            showDividers: false

            Card {
                Layout.fillWidth: true
                visible: PluginService.desktopWidgets.length === 0
                backgroundColor: Tokens.surface2
                cardRadius: Tokens.radiusMd
                shadowOffset: Tokens.buttonShadowOffset
                contentPadding: Tokens.spaceMd

                ColumnLayout {
                    anchors.fill: parent
                    spacing: Tokens.spaceXs

                    ThemedText {
                        text: "No desktop widget plugins found"
                        customSize: Tokens.fontBody
                        font.weight: Font.Bold
                        color: Tokens.textPrimary
                    }

                    ThemedText {
                        Layout.fillWidth: true
                        text: "Drop a plugin folder containing manifest.json and DesktopWidget.qml into ~/.local/share/veyra/plugins/desktop/<id>/, then click Rescan."
                        customSize: Tokens.fontCaption
                        color: Tokens.textMuted
                        wrapMode: Text.WordWrap
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: PluginService.desktopWidgets.length > 0
                spacing: Tokens.spaceSm

                Repeater {
                    model: PluginService.desktopWidgets

                    delegate: Card {
                        id: pluginCard

                        required property var modelData
                        readonly property string pluginId: String(modelData.id || "")
                        readonly property int screenCount: {
                            const _rev = DesktopWidgetRegistry.revision;
                            return DesktopWidgetRegistry.countForPlugin(pluginCard.pluginId, root.selectedScreen) + (_rev * 0);
                        }
                        readonly property bool isActiveOnScreen: screenCount > 0

                        Layout.fillWidth: true
                        implicitHeight: pluginCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: pluginCard.isActiveOnScreen ? Tokens.outlineActive : Tokens.outlineSubtle

                        RowLayout {
                            id: pluginCol

                            anchors.fill: parent
                            spacing: Tokens.spaceMd

                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: pluginCard.isActiveOnScreen ? Tokens.surfaceAccentWarm : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: pluginCard.isActiveOnScreen ? Tokens.outlineActive : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: pluginCard.modelData.icon || "pixel-layers"
                                    crisp: String(icon).startsWith("pixel-")
                                    iconSize: 18
                                    flat: true
                                    iconColor: pluginCard.isActiveOnScreen ? Tokens.accent : Tokens.textMuted
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: pluginCard.modelData.name || pluginCard.pluginId
                                        customSize: Tokens.fontBody
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: verLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: verLbl

                                            anchors.centerIn: parent
                                            text: "v" + (pluginCard.modelData.version || "1.0.0")
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: sizeLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: sizeLbl

                                            anchors.centerIn: parent
                                            text: (pluginCard.modelData.defaultWidth || 240) + "×" + (pluginCard.modelData.defaultHeight || 180)
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        visible: pluginCard.screenCount > 0
                                        implicitWidth: cntLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surfaceAccentWarm
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineActive

                                        ThemedText {
                                            id: cntLbl

                                            anchors.centerIn: parent
                                            text: pluginCard.screenCount + " active"
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.accent
                                        }
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    visible: String(pluginCard.modelData.description || "") !== ""
                                    text: String(pluginCard.modelData.description || "")
                                    customSize: Tokens.fontCaption
                                    color: Tokens.textMuted
                                    wrapMode: Text.WordWrap
                                }
                            }

                            VeyraButton {
                                implicitHeight: 32
                                text: "+ Add"
                                onClicked: DesktopWidgetRegistry.addWidget(pluginCard.pluginId, root.selectedScreen)
                            }

                            VeyraButton {
                                visible: pluginCard.screenCount > 0
                                variant: "danger"
                                implicitHeight: 32
                                text: "Remove All"
                                onClicked: DesktopWidgetRegistry.removeWidgetsByPlugin(pluginCard.pluginId, root.selectedScreen)
                            }

                            VeyraSwitch {
                                checked: pluginCard.isActiveOnScreen
                                onToggled: (checked) => DesktopWidgetRegistry.togglePluginOnScreen(pluginCard.pluginId, root.selectedScreen, checked)
                            }
                        }
                    }
                }
            }
        }

        // Community Plugin Catalog (strictly on-demand, zero background polling)
        AppGroup {
            Layout.columnSpan: grid.columns
            title: "Community Plugin Catalog"
            subtitle: "On-demand catalog from An-deomi/veyra-plugins"
            icon: "pixel-download"
            collapsible: true
            expanded: false
            summary: root.catalogLoading
                ? "Loading…"
                : (root.catalogLoaded ? (root.catalogPlugins.length + " in catalog") : "On-demand")
            showDividers: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                ThemedText {
                    Layout.fillWidth: true
                    text: root.catalogActionNote !== ""
                        ? root.catalogActionNote
                        : "Fetches registry.json only when requested — zero background polling."
                    customSize: Tokens.fontCaption
                    color: root.catalogActionNote !== "" ? Tokens.accent : Tokens.textMuted
                    wrapMode: Text.WordWrap
                }

                VeyraButton {
                    variant: "primary"
                    implicitHeight: 34
                    text: root.catalogLoading
                        ? "Loading…"
                        : (root.catalogLoaded ? "Refresh" : "Browse Catalog")
                    enabled: !root.catalogLoading && root.catalogBusyPluginId === ""
                    onClicked: root.fetchCatalog()
                }
            }

            Card {
                Layout.fillWidth: true
                visible: root.catalogError !== ""
                implicitHeight: catalogErrText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                backgroundColor: Tokens.surface2
                borderColor: Tokens.danger
                cardRadius: Tokens.radiusMd
                shadowOffset: Tokens.buttonShadowOffset
                contentPadding: Tokens.spaceMd

                ThemedText {
                    id: catalogErrText

                    anchors.fill: parent
                    text: root.catalogError
                    customSize: Tokens.fontCaption
                    color: Tokens.danger
                    wrapMode: Text.WordWrap
                }
            }

            Card {
                Layout.fillWidth: true
                visible: !root.catalogLoaded && !root.catalogLoading && root.catalogError === ""
                implicitHeight: catalogPromptText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                backgroundColor: Tokens.surface2
                cardRadius: Tokens.radiusMd
                shadowOffset: Tokens.buttonShadowOffset
                contentPadding: Tokens.spaceMd

                ThemedText {
                    id: catalogPromptText

                    anchors.fill: parent
                    text: "Click Browse Catalog to fetch available desktop widget plugins from GitHub and compare versions against your local folder."
                    customSize: Tokens.fontCaption
                    color: Tokens.textMuted
                    wrapMode: Text.WordWrap
                }
            }

            Card {
                Layout.fillWidth: true
                visible: root.catalogLoaded && !root.catalogLoading && root.catalogPlugins.length === 0 && root.catalogError === ""
                implicitHeight: catalogEmptyText.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                backgroundColor: Tokens.surface2
                cardRadius: Tokens.radiusMd
                shadowOffset: Tokens.buttonShadowOffset
                contentPadding: Tokens.spaceMd

                ThemedText {
                    id: catalogEmptyText

                    anchors.fill: parent
                    text: "No desktop widget plugins were returned by the catalog."
                    customSize: Tokens.fontCaption
                    color: Tokens.textMuted
                    wrapMode: Text.WordWrap
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                visible: root.catalogPlugins.length > 0
                spacing: Tokens.spaceSm

                Repeater {
                    model: root.catalogPlugins

                    delegate: Card {
                        id: catCard

                        required property var modelData
                        readonly property string pluginId: String(modelData.id || "")
                        readonly property string status: String(modelData.status || "available")
                        readonly property string installedVersion: String(modelData.installedVersion || "")
                        readonly property string remoteVersion: String(modelData.version || "1.0.0")
                        readonly property bool isBusy: root.catalogBusyPluginId === catCard.pluginId
                        readonly property bool actionsDisabled: root.catalogLoading || root.catalogBusyPluginId !== ""

                        Layout.fillWidth: true
                        implicitHeight: catRow.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: catCard.status === "update-available"
                            ? Tokens.outlineActive
                            : Tokens.outlineSubtle

                        RowLayout {
                            id: catRow

                            anchors.fill: parent
                            spacing: Tokens.spaceMd

                            Rectangle {
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusSm
                                color: catCard.status === "installed" || catCard.status === "update-available"
                                    ? Tokens.surfaceAccentWarm
                                    : Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: catCard.status === "update-available"
                                    ? Tokens.outlineActive
                                    : Tokens.outlineSubtle

                                SvgIcon {
                                    anchors.centerIn: parent
                                    icon: catCard.modelData.icon || "pixel-layers"
                                    crisp: String(icon).startsWith("pixel-")
                                    iconSize: 18
                                    flat: true
                                    iconColor: catCard.status === "installed" || catCard.status === "update-available"
                                        ? Tokens.accent
                                        : Tokens.textMuted
                                }
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: 2

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceXs

                                    ThemedText {
                                        text: catCard.modelData.name || catCard.pluginId
                                        customSize: Tokens.fontBody
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    Rectangle {
                                        implicitWidth: catVerLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: Tokens.surface1
                                        border.width: Tokens.outlineWidth
                                        border.color: Tokens.outlineSubtle

                                        ThemedText {
                                            id: catVerLbl

                                            anchors.centerIn: parent
                                            text: catCard.status === "update-available" && catCard.installedVersion !== ""
                                                ? ("v" + catCard.installedVersion + " → v" + catCard.remoteVersion)
                                                : ("v" + catCard.remoteVersion)
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: Tokens.textMuted
                                        }
                                    }

                                    Rectangle {
                                        implicitWidth: catStatusLbl.implicitWidth + 10
                                        implicitHeight: 18
                                        radius: Tokens.radiusSm
                                        color: catCard.status === "update-available"
                                            ? Tokens.surfaceAccentWarm
                                            : (catCard.status === "installed" ? Tokens.surface1 : Tokens.surface1)
                                        border.width: Tokens.outlineWidth
                                        border.color: catCard.status === "update-available"
                                            ? Tokens.outlineActive
                                            : Tokens.outlineSubtle

                                        ThemedText {
                                            id: catStatusLbl

                                            anchors.centerIn: parent
                                            text: catCard.status === "update-available"
                                                ? "Update"
                                                : (catCard.status === "installed" ? "Installed" : "Available")
                                            customSize: Tokens.fontMicro
                                            font.family: Tokens.displayFontFamily
                                            font.bold: true
                                            color: catCard.status === "update-available"
                                                ? Tokens.accent
                                                : Tokens.textMuted
                                        }
                                    }

                                    ThemedText {
                                        visible: String(catCard.modelData.author || "") !== ""
                                        text: "by " + String(catCard.modelData.author || "")
                                        customSize: Tokens.fontMicro + 1
                                        color: Tokens.textMuted
                                        elide: Text.ElideRight
                                    }

                                    Item { Layout.fillWidth: true }
                                }

                                ThemedText {
                                    Layout.fillWidth: true
                                    visible: String(catCard.modelData.description || "") !== ""
                                    text: String(catCard.modelData.description || "")
                                    customSize: Tokens.fontCaption
                                    color: Tokens.textMuted
                                    wrapMode: Text.WordWrap
                                }
                            }

                            VeyraButton {
                                visible: catCard.status === "available"
                                variant: "primary"
                                implicitHeight: 32
                                enabled: !catCard.actionsDisabled
                                text: catCard.isBusy && root.catalogBusyAction === "install"
                                    ? "Installing…"
                                    : "Install"
                                onClicked: root.runCatalogAction("install", catCard.pluginId)
                            }

                            VeyraButton {
                                visible: catCard.status === "update-available"
                                variant: "primary"
                                implicitHeight: 32
                                enabled: !catCard.actionsDisabled
                                text: catCard.isBusy && root.catalogBusyAction === "update"
                                    ? "Updating…"
                                    : "Update"
                                onClicked: root.runCatalogAction("update", catCard.pluginId)
                            }

                            VeyraButton {
                                visible: catCard.status === "installed" || catCard.status === "update-available"
                                variant: "danger"
                                implicitHeight: 32
                                enabled: !catCard.actionsDisabled
                                text: catCard.isBusy && root.catalogBusyAction === "uninstall"
                                    ? "Removing…"
                                    : "Uninstall"
                                onClicked: root.runCatalogAction("uninstall", catCard.pluginId)
                            }
                        }
                    }
                }
            }
        }

        // Active Instances Card (per selected monitor)
        AppGroup {
            Layout.columnSpan: grid.columns
            visible: root.activeInstances.length > 0
            title: "Active Instances on " + root.selectedScreen
            icon: "pixel-monitor"
            summary: root.activeInstances.length + " placed"
            collapsible: false
            showDividers: false

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceXs

                Repeater {
                    model: root.activeInstances.length

                    delegate: Card {
                        id: instCard

                        required property int index
                        readonly property var inst: root.activeInstances[index] || ({})
                        readonly property real syncedScale: inst.scale !== undefined
                            ? DesktopWidgetRegistry.clampScale(inst.scale)
                            : 1.0
                        readonly property real syncedOpacity: inst.opacity !== undefined
                            ? DesktopWidgetRegistry.clampOpacity(inst.opacity)
                            : 1.0
                        property real draftScale: syncedScale
                        property real pendingScale: syncedScale
                        property real draftOpacity: syncedOpacity
                        property real pendingOpacity: syncedOpacity

                        onSyncedScaleChanged: {
                            if (!scaleDebounce.running && !scaleSlider.pressed)
                                instCard.draftScale = instCard.syncedScale;
                        }

                        onSyncedOpacityChanged: {
                            if (!opacityDebounce.running && !opacitySlider.pressed)
                                instCard.draftOpacity = instCard.syncedOpacity;
                        }

                        Layout.fillWidth: true
                        implicitHeight: instCol.implicitHeight + Tokens.spaceSm * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: Tokens.outlineSubtle

                        Timer {
                            id: scaleDebounce

                            interval: 80
                            repeat: false
                            onTriggered: {
                                DesktopWidgetRegistry.updateWidgetData(root.selectedScreen, instCard.index, {
                                    "scale": instCard.pendingScale
                                });
                            }
                        }

                        Timer {
                            id: opacityDebounce

                            interval: 80
                            repeat: false
                            onTriggered: {
                                DesktopWidgetRegistry.updateWidgetData(root.selectedScreen, instCard.index, {
                                    "opacity": instCard.pendingOpacity
                                });
                            }
                        }

                        ColumnLayout {
                            id: instCol

                            anchors.fill: parent
                            spacing: Tokens.spaceXs

                            RowLayout {
                                id: instRow

                                Layout.fillWidth: true
                                spacing: Tokens.spaceSm

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 1

                                    ThemedText {
                                        text: "#" + (instCard.index + 1) + " · " + root.pluginLabel(instCard.inst.pluginId)
                                        customSize: Tokens.fontCaption + 1
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                    }

                                    ThemedText {
                                        text: "(" + (instCard.inst.x || 0) + ", " + (instCard.inst.y || 0) + ") · "
                                            + Math.round(instCard.draftScale * 100) + "% · "
                                            + Math.round(instCard.draftOpacity * 100) + "% op · z"
                                            + (instCard.inst.zIndex || 0)
                                        customSize: Tokens.fontMicro + 1
                                        font.family: Tokens.displayFontFamily
                                        color: Tokens.textMuted
                                    }
                                }

                                VeyraButton {
                                    variant: "ghost"
                                    implicitHeight: 28
                                    text: "Reset"
                                    onClicked: DesktopWidgetRegistry.resetWidget(root.selectedScreen, instCard.index)
                                }

                                VeyraButton {
                                    variant: "ghost"
                                    implicitHeight: 28
                                    text: "Raise"
                                    onClicked: DesktopWidgetRegistry.raiseWidget(root.selectedScreen, instCard.index)
                                }

                                VeyraButton {
                                    variant: "ghost"
                                    implicitHeight: 28
                                    text: "Lower"
                                    onClicked: DesktopWidgetRegistry.lowerWidget(root.selectedScreen, instCard.index)
                                }

                                VeyraButton {
                                    variant: "danger"
                                    implicitHeight: 28
                                    text: "Remove"
                                    onClicked: DesktopWidgetRegistry.removeWidget(root.selectedScreen, instCard.index)
                                }
                            }

                            GridLayout {
                                Layout.fillWidth: true
                                columns: width >= 540 ? 2 : 1
                                columnSpacing: Tokens.spaceMd
                                rowSpacing: Tokens.spaceXs

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceSm

                                    ThemedText {
                                        text: "Scale"
                                        customSize: Tokens.fontMicro + 1
                                        font.family: Tokens.displayFontFamily
                                        font.bold: true
                                        color: Tokens.textMuted
                                    }

                                    ThemedSlider {
                                        id: scaleSlider

                                        Layout.fillWidth: true
                                        from: 50
                                        to: 250
                                        stepSize: 5
                                        suffix: "%"
                                        showValue: true
                                        value: Math.round(instCard.draftScale * 100)
                                        onMoved: (val) => {
                                            const clamped = DesktopWidgetRegistry.clampScale(val / 100.0);
                                            instCard.draftScale = clamped;
                                            instCard.pendingScale = clamped;
                                            scaleDebounce.restart();
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: Tokens.spaceSm

                                    ThemedText {
                                        text: "Opacity"
                                        customSize: Tokens.fontMicro + 1
                                        font.family: Tokens.displayFontFamily
                                        font.bold: true
                                        color: Tokens.textMuted
                                    }

                                    ThemedSlider {
                                        id: opacitySlider

                                        Layout.fillWidth: true
                                        from: 25
                                        to: 100
                                        stepSize: 5
                                        suffix: "%"
                                        showValue: true
                                        value: Math.round(instCard.draftOpacity * 100)
                                        onMoved: (val) => {
                                            const clamped = DesktopWidgetRegistry.clampOpacity(val / 100.0);
                                            instCard.draftOpacity = clamped;
                                            instCard.pendingOpacity = clamped;
                                            opacityDebounce.restart();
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
