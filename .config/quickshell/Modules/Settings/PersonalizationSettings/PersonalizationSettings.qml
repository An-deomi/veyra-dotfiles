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
    id: appearanceRoot

    pageTitle: "Appearance"
    pageDescription: "Manage system typography and core desktop theme sync."
    pageIcon: "pixel-palette"

    property var availableFonts: ["Geist"]
    property string currentFontName: SettingsService.fontFamily || "Geist"
    property int currentFontSize: Math.round(11 * SettingsService.fontScale) || 11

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

    // ── Typography & Core ───────────────────────────────────────────────────────
    SettingsBentoGrid {
        id: typoGrid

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
                    label: "CORE THEMES"
                    value: appearanceRoot.enabledDynamicThemeCount + " / 10"
                    detail: "Desktop, terminal & dev sync"
                    active: appearanceRoot.enabledDynamicThemeCount > 0
                    clickable: false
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
}
