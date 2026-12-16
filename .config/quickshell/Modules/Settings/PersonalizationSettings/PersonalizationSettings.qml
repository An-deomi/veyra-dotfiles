import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: appearanceRoot

    pageTitle: "Appearance"
    pageDescription: "Manage system typography and application theme integrations."
    pageIcon: "pixel-palette"
    activeSubTab: "typography"

    property var availableFonts: ["Geist"]
    property string currentFontName: SettingsService.fontFamily || "Geist"
    property int currentFontSize: Math.round(11 * SettingsService.fontScale) || 11

    property string customTemplateStatus: "Import a Noctalia community-template folder or a local template file. Imported templates start disabled."
    property string customTemplateActionMode: ""
    property string customTemplateActionOutput: ""
    property string customTemplateActionError: ""
    property string customTemplatePreviewText: ""

    function updateCustomTemplateList(jsonText) {
        try {
            const items = JSON.parse(jsonText.trim());
            if (!Array.isArray(items))
                throw new Error("Template list was not an array.");
            customTemplateModel.clear();
            for (let i = 0; i < items.length; i++) {
                const item = items[i];
                customTemplateModel.append({
                    templateId: String(item.id || ""),
                    templateName: String(item.name || item.id || "Custom template"),
                    templateEnabled: Boolean(item.enabled),
                    templateSummary: String(item.summary || "Custom color template")
                });
            }
        } catch (error) {
            customTemplateStatus = "Could not read the custom-template list: " + error;
        }
    }

    function reloadCustomTemplateList() {
        if (!customTemplateListProcess.running)
            customTemplateListProcess.running = true;
    }

    function runCustomTemplateAction(argsList, mode) {
        if (customTemplateActionProcess.running) {
            customTemplateStatus = "A template operation is already running. Please wait for it to finish.";
            return;
        }
        customTemplateActionMode = mode;
        customTemplateActionOutput = "";
        customTemplateActionError = "";
        if (mode === "import") {
            customTemplateStatus = customTemplateSourceField.text.trim().startsWith("http")
                ? "Downloading template from GitHub…"
                : "Importing template from your device…";
        } else if (mode === "preview") {
            customTemplateStatus = "Preparing preview…";
        } else if (mode === "remove") {
            customTemplateStatus = "Removing template and checking backups…";
        } else if (mode === "set-enabled") {
            customTemplateStatus = "Updating template preference…";
        }
        customTemplateActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/custom_template_manager.py"].concat(argsList);
        customTemplateActionProcess.running = true;
    }

    function importCustomTemplate() {
        const source = customTemplateSourceField.text.trim();
        if (!source) {
            customTemplateStatus = "Enter a GitHub URL or choose a local file/folder first.";
            return;
        }
        let argsList = ["import", "--source", source];
        const name = customTemplateNameField.text.trim();
        const outputPath = customTemplateOutputField.text.trim();
        if (name)
            argsList.push("--name", name);
        if (outputPath)
            argsList.push("--output-path", outputPath);
        runCustomTemplateAction(argsList, "import");
    }

    property string themeStatusSummary: ""
    property int themeStatusFailedCount: 0
    property string themeStatusFailedNames: ""
    readonly property int enabledDynamicThemeCount: (SettingsService.dynamicThemeGtkEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeKColorSchemeEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeQtEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeHyprlandEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeSvgAssetsEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeKittyEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeNeovimEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeStarshipEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeBtopEnabled ? 1 : 0)
        + (SettingsService.dynamicThemeLazygitEnabled ? 1 : 0)
    readonly property int enabledAppThemeCount: (SettingsService.appThemeZenBrowserEnabled ? 1 : 0)
        + (SettingsService.appThemeSpicetifyEnabled ? 1 : 0)
        + (SettingsService.appThemeHeroicEnabled ? 1 : 0)
        + (SettingsService.appThemePapirusEnabled ? 1 : 0)
        + (SettingsService.appThemeTelegramEnabled ? 1 : 0)
        + (SettingsService.appThemeVSCodiumEnabled ? 1 : 0)
        + (SettingsService.appThemeSteamEnabled ? 1 : 0)

    function parseThemeStatus(raw) {
        try {
            const data = JSON.parse(raw);
            if (!data || !data.summary)
                return;
            const ok = Number(data.summary.ok || 0);
            const unchanged = Number(data.summary.unchanged || 0);
            const failed = Number(data.summary.failed || 0);
            const ms = Math.round(Number(data.totalDurationMs || 0));
            const failedList = [];
            if (Array.isArray(data.items)) {
                for (let i = 0; i < data.items.length; i++) {
                    if (data.items[i].status === "failed")
                        failedList.push(data.items[i].name);
                }
            }
            themeStatusFailedCount = failed;
            themeStatusFailedNames = failedList.join(", ");
            themeStatusSummary = (ok + unchanged) + " synced (" + ms + " ms)" + (failed > 0 ? " • " + failed + " failed: " + themeStatusFailedNames : "");
        } catch (e) {}
    }

    FileView {
        id: themeStatusWatcher

        path: XdgPaths.stateDir + "/theme_apply_status.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: appearanceRoot.parseThemeStatus(text())
    }

    function setCustomTemplateEnabled(templateId, enabled) {
        runCustomTemplateAction(["set-enabled", templateId, enabled ? "true" : "false"], "set-enabled");
    }

    function previewCustomTemplate(templateId) {
        runCustomTemplateAction(["preview", templateId], "preview");
    }

    function restoreCustomTemplate(templateId) {
        runCustomTemplateAction(["restore", templateId], "restore");
    }

    function removeCustomTemplate(templateId) {
        runCustomTemplateAction(["remove", templateId], "remove");
    }

    function applyFont() {
        SettingsService.fontFamily = appearanceRoot.currentFontName;
        SettingsService.applyFont(appearanceRoot.currentFontName, appearanceRoot.currentFontSize);
    }

    Component.onCompleted: {
        if (appearanceRoot.availableFonts.indexOf(appearanceRoot.currentFontName) === -1) {
            let arr = appearanceRoot.availableFonts.slice();
            arr.unshift(appearanceRoot.currentFontName);
            appearanceRoot.availableFonts = arr;
        }
    }

    Connections {
        function onFontFamilyChanged() {
            if (appearanceRoot.currentFontName !== SettingsService.fontFamily)
                appearanceRoot.currentFontName = SettingsService.fontFamily || "Geist";
        }

        function onFontScaleChanged() {
            appearanceRoot.currentFontSize = Math.round(11 * SettingsService.fontScale) || 11;
        }

        target: SettingsService
    }

    Process {
        id: fetchFontsProc

        command: ["sh", "-c", "fc-list : family | cut -d, -f1 | sort -u"]
        Component.onCompleted: running = true

        stdout: SplitParser {
            onRead: (data) => {
                if (data) {
                    let lines = data.split('\n').map((x) => {
                        return x.trim();
                    }).filter((x) => {
                        return x !== "";
                    });
                    let arr = appearanceRoot.availableFonts.slice();
                    let changed = false;
                    lines.forEach((l) => {
                        if (arr.indexOf(l) === -1) {
                            arr.push(l);
                            changed = true;
                        }
                    });
                    if (arr.indexOf(appearanceRoot.currentFontName) === -1) {
                        arr.unshift(appearanceRoot.currentFontName);
                        changed = true;
                    }
                    if (changed)
                        appearanceRoot.availableFonts = arr;
                }
            }
        }
    }

    function refreshAppThemes() {
        appThemeRefreshTimer.restart();
    }

    Timer {
        id: appThemeRefreshTimer

        interval: 500
        repeat: false
        onTriggered: {
            if (!appThemeRefreshProcess.running)
                appThemeRefreshProcess.running = true;
        }
    }

    Process {
        id: appThemeRefreshProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/apply_theme.py"]
    }

    ListModel {
        id: customTemplateModel
    }

    Process {
        id: customTemplateListProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/custom_template_manager.py", "list"]

        stdout: SplitParser {
            onRead: (data) => appearanceRoot.updateCustomTemplateList(data)
        }
        stderr: SplitParser {
            onRead: (data) => appearanceRoot.customTemplateStatus = data.trim()
        }
        onExited: function(exitCode, exitStatus) {
            if (exitCode !== 0)
                appearanceRoot.customTemplateStatus = "Could not load custom templates. Check the Quickshell log.";
        }
        Component.onCompleted: running = true
    }

    Process {
        id: customTemplateActionProcess

        command: []

        stdout: SplitParser {
            onRead: (data) => appearanceRoot.customTemplateActionOutput += data + "\n"
        }
        stderr: SplitParser {
            onRead: (data) => appearanceRoot.customTemplateActionError += data + "\n"
        }
        onExited: function(exitCode, exitStatus) {
            const completedMode = appearanceRoot.customTemplateActionMode;
            const output = appearanceRoot.customTemplateActionOutput.trim();
            const error = appearanceRoot.customTemplateActionError.trim();
            if (exitCode === 0 && completedMode === "preview") {
                appearanceRoot.customTemplatePreviewText = output || "The manager returned an empty preview.";
                appearanceRoot.customTemplateStatus = "Preview ready. No app files have been written.";
                customTemplatePreviewDialog.open();
            } else if (exitCode === 0) {
                appearanceRoot.customTemplateStatus = output || "Template operation completed.";
            } else {
                appearanceRoot.customTemplateStatus = error || output || "Template operation failed. Check the Quickshell log.";
            }
            appearanceRoot.customTemplateActionOutput = "";
            appearanceRoot.customTemplateActionError = "";
            appearanceRoot.reloadCustomTemplateList();
            if (exitCode === 0 && (completedMode === "set-enabled" || completedMode === "remove"))
                appearanceRoot.refreshAppThemes();
        }
    }

    FileDialog {
        id: customTemplateFileDialog

        title: "Select a custom theme template file"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Template files (*.toml *.css *.conf *.ini *.json *.yaml *.yml *.txt)", "All files (*)"]
        onAccepted: customTemplateSourceField.text = selectedFile.toString()
    }

    FolderDialog {
        id: customTemplateFolderDialog

        title: "Select a Noctalia template folder"
        onAccepted: customTemplateSourceField.text = selectedFolder.toString()
    }

    Dialog {
        id: customTemplatePreviewDialog

        title: "Generated theme preview"
        modal: true
        anchors.centerIn: Overlay.overlay
        width: Math.min(720, Math.max(320, appearanceRoot.width - 48))
        height: Math.min(560, Math.max(300, appearanceRoot.height - 48))
        standardButtons: Dialog.Close

        background: Rectangle {
            color: Tokens.surface0
            radius: Tokens.radiusLg
            border.width: Tokens.outlineWidth
            border.color: Tokens.outlineSubtle
        }

        contentItem: ScrollView {
            id: customTemplatePreviewScroll

            clip: true
            contentWidth: availableWidth
            ScrollBar.vertical.policy: ScrollBar.AsNeeded

            Text {
                width: customTemplatePreviewScroll.availableWidth
                text: appearanceRoot.customTemplatePreviewText
                color: Tokens.textPrimary
                wrapMode: Text.WrapAnywhere
                textFormat: Text.PlainText
                font.family: "monospace"
                font.pixelSize: 11
            }
        }
    }

    stickyHeader: SettingsSubTabBar {
        currentTab: appearanceRoot.activeSubTab
        tabs: [
            { id: "typography", label: "Typography & Core", icon: "pixel-palette" },
            { id: "apps", label: "App Themes", icon: "pixel-apps", badge: appearanceRoot.enabledAppThemeCount + "/7" },
            { id: "custom", label: "Custom Templates", icon: "pixel-folder", badge: customTemplateModel.count > 0 ? String(customTemplateModel.count) : "" }
        ]
        onTabSelected: (tabId) => {
            appearanceRoot.activeSubTab = tabId;
            appearanceRoot.resetScroll();
        }
    }

    // ── Sub-Tab 1: Typography & Core ────────────────────────────────────────────
    SettingsBentoGrid {
        id: typoGrid

        subTabKey: "typography"
        visible: appearanceRoot.activeSubTab === "typography"

        // Hero specimen + live status Bento strip
        GridLayout {
            id: heroGrid

            Layout.columnSpan: typoGrid.columns
            Layout.fillWidth: true
            columns: width >= 720 ? 2 : 1
            columnSpacing: Tokens.spaceMd
            rowSpacing: Tokens.spaceMd

            BentoCard {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: heroGrid.columns >= 2 ? Math.round((heroGrid.width - heroGrid.columnSpacing) * 0.63) : heroGrid.width
                Layout.fillHeight: true
                eyebrow: "LIVE SPECIMEN"
                title: appearanceRoot.currentFontName
                icon: "pixel-palette"

                headerActions: [
                    VeyraButton {
                        variant: "primary"
                        text: appThemeRefreshProcess.running ? "Applying…" : "Re-apply Now"
                        enabled: !appThemeRefreshProcess.running
                        onClicked: appearanceRoot.refreshAppThemes()
                    }
                ]

                ThemedText {
                    Layout.fillWidth: true
                    text: "Aa Bb Cc  0123"
                    customSize: Constants.size2Xl + 4
                    font.family: appearanceRoot.currentFontName
                    font.weight: Font.Bold
                    font.features: ({ "tnum": 1 })
                    color: Tokens.textPrimary
                    elide: Text.ElideRight
                }

                Item {
                    Layout.fillHeight: true
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Constants.sizeSm

                    ThemedText {
                        Layout.fillWidth: true
                        text: appearanceRoot.currentFontName + " · " + SettingsService.fontScale.toFixed(2) + "x · " + appearanceRoot.currentFontSize + " pt"
                        customSize: Constants.sizeXs + 1
                        font.features: ({ "tnum": 1 })
                        color: Tokens.textMuted
                        elide: Text.ElideRight
                    }

                    Row {
                        spacing: 5
                        Layout.alignment: Qt.AlignVCenter

                        Repeater {
                            model: [Theme.opaqueBg, Theme.fg, Theme.accent, Theme.accentComplementary]

                            delegate: Rectangle {
                                required property color modelData

                                width: 16
                                height: 16
                                radius: 5
                                color: modelData
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineSubtle
                            }
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: heroGrid.columns >= 2 ? Math.round((heroGrid.width - heroGrid.columnSpacing) * 0.37) : heroGrid.width
                Layout.fillHeight: true
                spacing: Tokens.spaceMd

                BentoStatTile {
                    icon: "pixel-refresh"
                    label: "SYNC STATUS"
                    value: appearanceRoot.themeStatusFailedCount > 0
                        ? (appearanceRoot.themeStatusFailedCount + " failed")
                        : (appearanceRoot.themeStatusSummary !== "" ? "Synced" : "Ready")
                    detail: appearanceRoot.themeStatusFailedCount > 0
                        ? appearanceRoot.themeStatusFailedNames
                        : (appearanceRoot.themeStatusSummary !== "" ? appearanceRoot.themeStatusSummary : "Wallpaper palette active")
                    active: appearanceRoot.themeStatusFailedCount === 0 && appearanceRoot.themeStatusSummary !== ""
                    attention: appearanceRoot.themeStatusFailedCount > 0
                }

                BentoStatTile {
                    icon: "pixel-apps"
                    label: "INTEGRATIONS"
                    value: (appearanceRoot.enabledDynamicThemeCount + appearanceRoot.enabledAppThemeCount) + " enabled"
                    detail: appearanceRoot.enabledDynamicThemeCount + "/10 core · " + appearanceRoot.enabledAppThemeCount + "/7 apps"
                    active: true
                    clickable: true
                    onClicked: {
                        appearanceRoot.activeSubTab = "apps";
                        appearanceRoot.resetScroll();
                    }
                }
            }
        }

        AppGroup {
            id: fontsGroup

            Layout.columnSpan: typoGrid.columns
            title: "System Fonts"
            icon: "pixel-palette"
            summary: appearanceRoot.currentFontName + " · " + SettingsService.fontScale.toFixed(2) + "x"
            collapsible: false
            columns: typoGrid.columns
            showDividers: false

            ThemedSelect {
                id: fontSelect

                function updateSelection() {
                    for (let i = 0; i < appearanceRoot.availableFonts.length; i++) {
                        if (appearanceRoot.availableFonts[i] === appearanceRoot.currentFontName) {
                            fontSelect.currentIndex = i;
                            return;
                        }
                    }
                    fontSelect.currentIndex = 0;
                }

                label: "System Font"
                description: "Global font for GTK, Qt and Shell"
                comboWidth: 220
                searchable: true
                model: appearanceRoot.availableFonts
                Component.onCompleted: updateSelection()
                onModelChanged: updateSelection()
                onActivated: (index) => {
                    let newFont = model[index];
                    if (appearanceRoot.currentFontName !== newFont) {
                        appearanceRoot.currentFontName = newFont;
                        appearanceRoot.applyFont();
                    }
                }

                Connections {
                    function onCurrentFontNameChanged() {
                        fontSelect.updateSelection();
                    }

                    target: appearanceRoot
                }
            }

            SettingSpinBox {
                label: "Global Font Scale"
                description: "Scales fonts across Quickshell, GTK and Qt"
                from: 0.7
                to: 2.5
                stepSize: 0.05
                value: SettingsService.fontScale
                suffix: "x"
                decimals: 2
                onMoved: (val) => {
                    let newSize = Math.round(11 * val);
                    if (appearanceRoot.currentFontSize !== newSize) {
                        appearanceRoot.currentFontSize = newSize;
                        SettingsService.fontScale = val;
                        appearanceRoot.applyFont();
                    } else {
                        SettingsService.fontScale = val;
                    }
                }
            }
        }

        Rectangle {
            Layout.columnSpan: typoGrid.columns
            Layout.fillWidth: true
            visible: appearanceRoot.themeStatusFailedCount > 0
            implicitHeight: failedRow.implicitHeight + Constants.sizeSm * 2
            radius: Tokens.radiusMd
            color: Tokens.dangerTint
            border.width: Tokens.outlineWidth
            border.color: Tokens.danger

            RowLayout {
                id: failedRow

                anchors.fill: parent
                anchors.margins: Constants.sizeSm
                spacing: Constants.sizeXs

                ThemedText {
                    Layout.fillWidth: true
                    text: "Last sync had errors: " + appearanceRoot.themeStatusFailedNames
                    customSize: Constants.sizeXs + 1
                    font.weight: Font.Bold
                    color: Tokens.danger
                    wrapMode: Text.WordWrap
                }

                VeyraButton {
                    text: appThemeRefreshProcess.running ? "Applying…" : "Re-apply Now"
                    enabled: !appThemeRefreshProcess.running
                    onClicked: appearanceRoot.refreshAppThemes()
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Desktop & Appearance"
            icon: "pixel-palette"
            badge: "5"
            showBadge: true
            collapsible: false
            showDividers: true

            SettingToggle {
                label: "GTK"
                description: "Update generated GTK 3 and GTK 4 colors."
                checked: SettingsService.dynamicThemeGtkEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeGtkEnabled) {
                        SettingsService.dynamicThemeGtkEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "KDE Color Scheme"
                description: "Update the generated KDE color scheme."
                checked: SettingsService.dynamicThemeKColorSchemeEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeKColorSchemeEnabled) {
                        SettingsService.dynamicThemeKColorSchemeEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Qt Applications"
                description: "Update the qt6ct palette and color settings."
                checked: SettingsService.dynamicThemeQtEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeQtEnabled) {
                        SettingsService.dynamicThemeQtEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Hyprland"
                description: "Update generated compositor colors."
                checked: SettingsService.dynamicThemeHyprlandEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeHyprlandEnabled) {
                        SettingsService.dynamicThemeHyprlandEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Shell SVG Assets"
                description: "Update supported SVG assets with palette colors."
                checked: SettingsService.dynamicThemeSvgAssetsEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeSvgAssetsEnabled) {
                        SettingsService.dynamicThemeSvgAssetsEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Terminal & Developer"
            icon: "pixel-sliders"
            badge: "5"
            showBadge: true
            collapsible: false
            showDividers: true

            SettingToggle {
                label: "Kitty Terminal"
                description: "Update the generated Kitty terminal palette."
                checked: SettingsService.dynamicThemeKittyEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeKittyEnabled) {
                        SettingsService.dynamicThemeKittyEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Neovim"
                description: "Update Veyra's generated Neovim theme."
                checked: SettingsService.dynamicThemeNeovimEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeNeovimEnabled) {
                        SettingsService.dynamicThemeNeovimEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Starship"
                description: "Update generated prompt colors in Starship's config."
                checked: SettingsService.dynamicThemeStarshipEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeStarshipEnabled) {
                        SettingsService.dynamicThemeStarshipEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "btop"
                description: "Update the generated btop theme."
                checked: SettingsService.dynamicThemeBtopEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeBtopEnabled) {
                        SettingsService.dynamicThemeBtopEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "lazygit"
                description: "Update the generated lazygit theme section."
                checked: SettingsService.dynamicThemeLazygitEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.dynamicThemeLazygitEnabled) {
                        SettingsService.dynamicThemeLazygitEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }
        }
    }

    // ── Sub-Tab 2: App Themes ───────────────────────────────────────────────────
    SettingsBentoGrid {
        id: appsGrid

        subTabKey: "apps"
        visible: appearanceRoot.activeSubTab === "apps"

        AppGroup {
            id: appThemesGroup

            Layout.columnSpan: appsGrid.columns
            title: "App Themes"
            icon: "pixel-apps"
            badge: appearanceRoot.enabledAppThemeCount + " / 7"
            summary: appearanceRoot.enabledAppThemeCount + " / 7 active"
            columns: appsGrid.columns
            collapsible: false
            showDividers: false

            SettingToggle {
                label: "Zen Browser"
                description: "Apply Matugen CSS to detected Zen profiles"
                checked: SettingsService.appThemeZenBrowserEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeZenBrowserEnabled) {
                        SettingsService.appThemeZenBrowserEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Spotify / Spicetify"
                description: "Generate Comfy and Colorful palettes and apply Spicetify"
                checked: SettingsService.appThemeSpicetifyEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeSpicetifyEnabled) {
                        SettingsService.appThemeSpicetifyEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Heroic Launcher"
                description: "Generate Matugen CSS; select the theme in Heroic once"
                checked: SettingsService.appThemeHeroicEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeHeroicEnabled) {
                        SettingsService.appThemeHeroicEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Papirus Icons"
                description: "Match folder colors and dark/light variant to the palette"
                checked: SettingsService.appThemePapirusEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemePapirusEnabled) {
                        SettingsService.appThemePapirusEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Telegram Desktop"
                description: "Generate a Veyra theme file; import/select it in Telegram"
                checked: SettingsService.appThemeTelegramEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeTelegramEnabled) {
                        SettingsService.appThemeTelegramEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "VSCodium"
                description: "Match NoctaliaTheme UI colors to the Veyra wallpaper palette"
                checked: SettingsService.appThemeVSCodiumEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeVSCodiumEnabled) {
                        SettingsService.appThemeVSCodiumEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }

            SettingToggle {
                label: "Steam"
                description: "Sync Steam UI colors live over CEF to match the Veyra palette"
                checked: SettingsService.appThemeSteamEnabled
                onCheckedChanged: {
                    if (checked !== SettingsService.appThemeSteamEnabled) {
                        SettingsService.appThemeSteamEnabled = checked;
                        appearanceRoot.refreshAppThemes();
                    }
                }
            }
        }
    }

    // ── Sub-Tab 3: Custom Templates ─────────────────────────────────────────────
    SettingsBentoGrid {
        id: customGrid

        subTabKey: "custom"
        visible: appearanceRoot.activeSubTab === "custom"

        AppGroup {
            id: customTemplatesGroup

            Layout.columnSpan: customGrid.columns
            title: "Custom App Templates"
            icon: "pixel-folder"
            badge: "GitHub + local"
            summary: customTemplateModel.count + " imported"
            collapsible: false
            showDividers: false

            ThemedText {
                text: "Import Noctalia community templates or a file from your device. Leave the name blank to detect it from the template manifest or filename. Imports start disabled; previewing never writes app files."
                customSize: 11
                color: Tokens.textMuted
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    id: customTemplateSourceField

                    Layout.fillWidth: true
                    enabled: !customTemplateActionProcess.running
                    placeholderText: "GitHub template-folder URL or local path"
                    showSubmitHint: false
                }

                VeyraButton {
                    text: "File"
                    enabled: !customTemplateActionProcess.running
                    onClicked: customTemplateFileDialog.open()
                }

                VeyraButton {
                    text: "Folder"
                    enabled: !customTemplateActionProcess.running
                    onClicked: customTemplateFolderDialog.open()
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                VeyraTextField {
                    id: customTemplateNameField

                    Layout.fillWidth: true
                    enabled: !customTemplateActionProcess.running
                    placeholderText: "Name (optional — auto-detected)"
                    showSubmitHint: false
                }

                VeyraTextField {
                    id: customTemplateOutputField

                    Layout.fillWidth: true
                    enabled: !customTemplateActionProcess.running
                    placeholderText: "Output path (standalone file only)"
                    showSubmitHint: false
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs

                BusyIndicator {
                    visible: customTemplateActionProcess.running
                        && appearanceRoot.customTemplateActionMode === "import"
                    running: visible
                    implicitWidth: 26
                    implicitHeight: 26
                    Accessible.name: "Importing custom template"
                }

                VeyraButton {
                    variant: "primary"
                    text: customTemplateActionProcess.running && appearanceRoot.customTemplateActionMode === "import"
                        ? (customTemplateSourceField.text.trim().startsWith("http") ? "Downloading…" : "Importing…")
                        : "Import Template"
                    enabled: !customTemplateActionProcess.running
                    onClicked: appearanceRoot.importCustomTemplate()
                }

                Item { Layout.fillWidth: true }

                ThemedText {
                    text: customTemplateModel.count + " imported"
                    customSize: 10
                    color: Tokens.textMuted
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeXs
                visible: customTemplateModel.count > 0

                Repeater {
                    model: customTemplateModel

                    delegate: Card {
                        required property string templateId
                        required property string templateName
                        required property bool templateEnabled
                        required property string templateSummary

                        Layout.fillWidth: true
                        implicitHeight: tplRow.implicitHeight + Constants.sizeSm * 2 + Tokens.buttonShadowOffset
                        contentPadding: Constants.sizeSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: templateEnabled ? Tokens.outlineActive : Tokens.outlineSubtle

                        RowLayout {
                            id: tplRow

                            anchors.fill: parent
                            spacing: Constants.sizeXs

                            SettingToggle {
                                Layout.fillWidth: true
                                enabled: !customTemplateActionProcess.running
                                label: templateName
                                description: templateSummary
                                checked: templateEnabled
                                onToggled: (checked) => appearanceRoot.setCustomTemplateEnabled(templateId, checked)
                            }

                            VeyraButton {
                                text: "Preview"
                                enabled: !customTemplateActionProcess.running
                                onClicked: appearanceRoot.previewCustomTemplate(templateId)
                            }

                            VeyraButton {
                                text: "Restore"
                                enabled: !customTemplateActionProcess.running
                                onClicked: appearanceRoot.restoreCustomTemplate(templateId)
                            }

                            VeyraButton {
                                variant: "danger"
                                text: "Remove"
                                enabled: !customTemplateActionProcess.running
                                onClicked: appearanceRoot.removeCustomTemplate(templateId)
                            }
                        }
                    }
                }
            }

            ThemedText {
                text: appearanceRoot.customTemplateStatus
                color: Tokens.textMuted
                customSize: Constants.sizeXs
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
    }
}
