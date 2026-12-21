import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.Core
import qs.Core.Components
import qs.Core.Services
import qs.Modules.Settings.Components

AppContainer {
    id: root

    pageTitle: "Theme Studio"
    pageDescription: "Build, preview, and save Veyra color palettes."
    pageIcon: "pixel-sparkles"
    activeSubTab: "palette"

    property color draftBg: Theme.opaqueBg
    property color draftFg: Theme.fg
    property color draftAccent: Theme.accent
    property color draftComplementary: Theme.accentComplementary
    property string presetName: ""
    property string statusText: ""
    property var savedPresets: []
    property var riceProfiles: []
    property string riceProfileName: ""
    property string riceProfileStatus: ""
    property string riceProfileActionMode: ""
    property var appTemplates: []
    property var paletteTokens: [
        "accent", "accentComplementary", "bg", "opaqueBg", "bgSecondary", "bgTertiary",
        "bgAccent", "bgAccentComplementary", "fg", "muted", "border", "shadow", "overlayBase",
        "source_color", "primary", "primary_container", "on_primary", "secondary",
        "secondary_container", "tertiary", "tertiary_container", "surface", "surface_variant",
        "surface_bright", "surface_dim", "surface_container_lowest", "surface_container_low",
        "surface_container", "surface_container_high", "surface_container_highest",
        "on_surface", "on_surface_variant", "background", "on_background",
        "outline", "outline_variant", "error", "error_container"
    ]
    property string appTemplateStatus: ""
    readonly property int enabledAppTemplateCount: {
        let count = 0;
        for (let i = 0; i < appTemplates.length; i++) {
            if (appTemplates[i] && appTemplates[i].enabled)
                count++;
        }
        return count;
    }

    readonly property var schemeTypeChoices: [
        "auto",
        "scheme-fidelity",
        "scheme-tonal-spot",
        "scheme-expressive",
        "scheme-vibrant",
        "scheme-content",
        "scheme-neutral",
        "scheme-monochrome",
        "scheme-rainbow",
        "scheme-fruit-salad"
    ]
    readonly property var schemeTypeNames: ({
        "auto": "Auto",
        "scheme-fidelity": "Fidelity",
        "scheme-tonal-spot": "Tonal Spot",
        "scheme-expressive": "Expressive",
        "scheme-vibrant": "Vibrant",
        "scheme-content": "Content",
        "scheme-neutral": "Neutral",
        "scheme-monochrome": "Monochrome",
        "scheme-rainbow": "Rainbow",
        "scheme-fruit-salad": "Fruit Salad"
    })
    readonly property var contrastOptions: [
        { text: "Soft", value: -0.5 },
        { text: "Standard", value: 0.0 },
        { text: "High", value: 0.5 },
        { text: "Max", value: 1.0 }
    ]

    function schemeTypeIndex(value) {
        const idx = schemeTypeChoices.indexOf(value);
        return idx >= 0 ? idx : 0;
    }

    function snappedContrast(value) {
        let best = 0.0;
        let bestDiff = 999;
        for (let i = 0; i < contrastOptions.length; i++) {
            const diff = Math.abs(Number(value) - contrastOptions[i].value);
            if (diff < bestDiff) {
                bestDiff = diff;
                best = contrastOptions[i].value;
            }
        }
        return best;
    }

    function contrastName(value) {
        const snapped = snappedContrast(value);
        for (let i = 0; i < contrastOptions.length; i++) {
            if (contrastOptions[i].value === snapped)
                return contrastOptions[i].text;
        }
        return "Standard";
    }

    Timer {
        id: schemeReapplyTimer

        interval: 450
        repeat: false
        onTriggered: Theme.reapplyExternalThemes()
    }

    function syncDraft() {
        draftBg = Theme.opaqueBg;
        draftFg = Theme.fg;
        draftAccent = Theme.accent;
        draftComplementary = Theme.accentComplementary;
    }

    function applyDraft() {
        Theme.generateFromWallpaper = false;
        Theme.applyScheme({
            name: "Custom",
            bg: String(draftBg),
            fg: String(draftFg),
            accent: String(draftAccent),
            accentComplementary: String(draftComplementary)
        });
        statusText = "Custom palette applied. Wallpaper automation is paused until you enable it again.";
    }

    function applyWallpaperVariant(dark) {
        if (!Theme.wallpaperColors || !Theme.wallpaperColors.dark || !Theme.wallpaperColors.light) {
            statusText = "Generate a wallpaper palette first by enabling Dynamic Colors.";
            return;
        }
        Theme.applyWallpaperTheme(dark);
        syncDraft();
        statusText = dark ? "Wallpaper dark palette applied." : "Wallpaper light palette applied.";
    }

    function savePreset() {
        const name = presetName.trim();
        if (!name) {
            statusText = "Enter a name for this palette.";
            return;
        }
        const palette = {
            bg: String(draftBg),
            fg: String(draftFg),
            accent: String(draftAccent),
            accentComplementary: String(draftComplementary)
        };
        presetActionMode = "save";
        presetActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "save", name, JSON.stringify(palette)];
        presetActionProcess.running = true;
    }

    function loadPreset(preset) {
        if (!preset)
            return;
        Theme.generateFromWallpaper = false;
        Theme.applyScheme({
            name: preset.name,
            bg: preset.bg,
            fg: preset.fg,
            accent: preset.accent,
            accentComplementary: preset.accentComplementary
        });
        syncDraft();
        statusText = "Applied " + preset.name + ".";
    }

    function deletePreset(id) {
        presetActionMode = "delete";
        presetActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "delete", id];
        presetActionProcess.running = true;
    }

    function exportCurrentPalette(path) {
        const palette = {
            bg: String(draftBg),
            fg: String(draftFg),
            accent: String(draftAccent),
            accentComplementary: String(draftComplementary)
        };
        presetActionMode = "export";
        presetActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "export", Theme.currentScheme || "Custom", JSON.stringify(palette), path];
        presetActionProcess.running = true;
    }

    function reloadPresets() {
        if (!presetListProcess.running)
            presetListProcess.running = true;
    }

    function reloadRiceProfiles() {
        if (!riceProfileListProcess.running)
            riceProfileListProcess.running = true;
    }

    function reloadAppTemplates() {
        if (!appTemplateListProcess.running)
            appTemplateListProcess.running = true;
    }

    function openTemplatesFolder() {
        openTemplatesFolderProc.running = false;
        openTemplatesFolderProc.running = true;
    }

    function runAppTemplateAction(argsList, pendingStatus) {
        if (appTemplateActionProcess.running) {
            appTemplateStatus = "Another template action is already running…";
            return;
        }
        appTemplateStatus = pendingStatus || "Updating template…";
        appTemplateActionProcess.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/theme/template_engine.py"
        ].concat(argsList);
        appTemplateActionProcess.running = true;
    }

    function toggleAppTemplate(tpl, checked) {
        if (!tpl || !tpl.id)
            return;
        if (tpl.settingKey && SettingsService[tpl.settingKey] !== undefined)
            SettingsService[tpl.settingKey] = checked;
        if (checked) {
            runAppTemplateAction(["set-enabled", tpl.id, "true"], "Enabling " + tpl.name + "…");
        } else {
            runAppTemplateAction(["restore", tpl.id], "Disabling " + tpl.name + "…");
        }
    }

    function applyAppTemplateNow(tpl) {
        if (!tpl || !tpl.id)
            return;
        runAppTemplateAction(["apply", "--id", tpl.id, "--force"], "Applying " + tpl.name + "…");
    }

    function setAppTemplateMapping(tpl, slot, tokenKey) {
        if (!tpl || !tpl.id || !slot)
            return;
        runAppTemplateAction(["set-override", tpl.id, slot, tokenKey], "Updating " + tpl.name + " mapping…");
    }

    function resetAppTemplateMappings(tpl) {
        if (!tpl || !tpl.id)
            return;
        runAppTemplateAction(["reset-overrides", tpl.id], "Resetting " + tpl.name + " mappings…");
    }

    function previewColorForToken(tokenKey) {
        switch (tokenKey) {
        case "accent":
        case "source_color":
        case "primary":
            return Theme.accent;
        case "accentComplementary":
        case "secondary":
        case "inverse_primary":
            return Theme.accentComplementary;
        case "error":
        case "on_error":
        case "error_container":
        case "on_error_container":
            return Theme.accentComplementary;
        case "bg":
        case "background":
            return Theme.bg;
        case "opaqueBg":
        case "surface":
        case "surface_dim":
        case "surface_container_lowest":
            return Theme.opaqueBg;
        case "bgSecondary":
        case "surface_variant":
        case "surface_container":
        case "surface_container_low":
            return Theme.bgSecondary;
        case "bgTertiary":
        case "surface_bright":
        case "surface_container_high":
        case "surface_container_highest":
            return Theme.bgTertiary;
        case "bgAccent":
        case "primary_container":
        case "tertiary_container":
            return Theme.bgAccent;
        case "bgAccentComplementary":
        case "secondary_container":
            return Theme.bgAccentComplementary;
        case "fg":
        case "on_surface":
        case "on_background":
        case "on_primary":
        case "on_primary_container":
        case "on_secondary":
        case "on_secondary_container":
        case "on_tertiary":
        case "on_tertiary_container":
            return Theme.fg;
        case "muted":
        case "on_surface_variant":
            return Theme.muted;
        case "border":
        case "outline":
        case "outline_variant":
            return Theme.border;
        case "shadow":
            return Theme.shadow;
        case "overlayBase":
        case "tertiary":
            return Theme.overlayBase;
        default:
            return Theme.accent;
        }
    }

    function snapshotCurrentRiceProfile() {
        return {
            barStyle: SettingsService.barStyle,
            shellBackgroundOpacity: Number(SettingsService.shellBackgroundOpacity.toFixed(2)),
            matugenSchemeType: SettingsService.matugenSchemeType,
            matugenContrast: root.snappedContrast(SettingsService.matugenContrast),
            hyprBorderSize: HyprlandService.hyprBorderSize,
            hyprBorderStyle: SettingsService.hyprBorderStyle,
            hyprBorderAngle: SettingsService.hyprBorderAngle,
            hyprAnimBorderSpin: SettingsService.hyprAnimBorderSpin,
            hyprSmartBorderless: SettingsService.hyprSmartBorderless,
            hyprRounding: HyprlandService.hyprRounding,
            hyprRoundingPower: Number(HyprlandService.hyprRoundingPower.toFixed(1)),
            hyprGapsIn: HyprlandService.hyprGapsIn,
            hyprGapsOut: HyprlandService.hyprGapsOut,
            hyprSmartGaps: SettingsService.hyprSmartGaps,
            hyprBlur: HyprlandService.hyprBlur,
            hyprBlurSize: HyprlandService.hyprBlurSize,
            hyprBlurPasses: HyprlandService.hyprBlurPasses,
            hyprBlurXray: HyprlandService.hyprBlurXray,
            hyprShadow: HyprlandService.hyprShadow,
            shadowGlowEnabled: SettingsService.shadowGlowEnabled,
            hyprActiveOpacity: HyprlandService.hyprActiveOpacity,
            hyprInactiveOpacity: HyprlandService.hyprInactiveOpacity,
            terminalOpacityFoot: SettingsService.terminalOpacityFoot,
            terminalOpacityKitty: SettingsService.terminalOpacityKitty,
            enableAnimations: HyprlandService.enableAnimations,
            animationSpeedFactor: Number(HyprlandService.animationSpeedFactor.toFixed(1)),
            pixelModeEnabled: SettingsService.pixelModeEnabled
        };
    }

    function saveRiceProfile() {
        const name = riceProfileName.trim();
        if (!name) {
            riceProfileStatus = "Enter a name for this rice profile.";
            return;
        }
        riceProfileActionMode = "save";
        riceProfileActionProcess.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/rice_profile_manager.py",
            "save",
            name,
            JSON.stringify(snapshotCurrentRiceProfile())
        ];
        riceProfileActionProcess.running = true;
    }

    function deleteRiceProfile(profileId) {
        riceProfileActionMode = "delete";
        riceProfileActionProcess.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/system/rice_profile_manager.py",
            "delete",
            profileId
        ];
        riceProfileActionProcess.running = true;
    }

    function applyRiceProfile(profile) {
        if (!profile || !profile.settings)
            return;
        const s = profile.settings;
        const prevScheme = SettingsService.matugenSchemeType;
        const prevContrast = SettingsService.matugenContrast;

        if (s.barStyle !== undefined)
            SettingsService.barStyle = s.barStyle;
        if (s.shellBackgroundOpacity !== undefined) {
            const bgAlpha = Number(s.shellBackgroundOpacity);
            SettingsService.shellBackgroundOpacity = bgAlpha;
            SettingsService.islandBackgroundOpacity = bgAlpha;
            SettingsService.convexBackgroundOpacity = bgAlpha;
        }
        if (s.matugenSchemeType !== undefined)
            SettingsService.matugenSchemeType = s.matugenSchemeType;
        if (s.matugenContrast !== undefined)
            SettingsService.matugenContrast = Number(s.matugenContrast);
        if (s.hyprBorderStyle !== undefined)
            SettingsService.hyprBorderStyle = s.hyprBorderStyle;
        if (s.hyprBorderAngle !== undefined)
            SettingsService.hyprBorderAngle = Number(s.hyprBorderAngle);
        if (s.hyprAnimBorderSpin !== undefined)
            SettingsService.hyprAnimBorderSpin = Boolean(s.hyprAnimBorderSpin);
        if (s.hyprSmartBorderless !== undefined)
            SettingsService.hyprSmartBorderless = Boolean(s.hyprSmartBorderless);
        if (s.hyprSmartGaps !== undefined)
            SettingsService.hyprSmartGaps = Boolean(s.hyprSmartGaps);
        if (s.shadowGlowEnabled !== undefined)
            SettingsService.shadowGlowEnabled = Boolean(s.shadowGlowEnabled);
        if (s.terminalOpacityFoot !== undefined)
            SettingsService.terminalOpacityFoot = Number(s.terminalOpacityFoot);
        if (s.terminalOpacityKitty !== undefined)
            SettingsService.terminalOpacityKitty = Number(s.terminalOpacityKitty);

        if (s.hyprBorderSize !== undefined)
            HyprlandService.hyprBorderSize = Number(s.hyprBorderSize);
        if (s.hyprRounding !== undefined)
            HyprlandService.hyprRounding = Number(s.hyprRounding);
        if (s.hyprRoundingPower !== undefined)
            HyprlandService.hyprRoundingPower = Number(s.hyprRoundingPower);
        if (s.hyprGapsIn !== undefined)
            HyprlandService.hyprGapsIn = Number(s.hyprGapsIn);
        if (s.hyprGapsOut !== undefined)
            HyprlandService.hyprGapsOut = Number(s.hyprGapsOut);
        if (s.hyprBlur !== undefined) {
            HyprlandService.hyprBlur = Boolean(s.hyprBlur);
            SettingsService.islandBackdropBlur = Boolean(s.hyprBlur);
            SettingsService.convexBackdropBlur = Boolean(s.hyprBlur);
        }
        if (s.pixelModeEnabled !== undefined)
            SettingsService.pixelModeEnabled = Boolean(s.pixelModeEnabled);
        else
            SettingsService.pixelModeEnabled = false;
        if (s.hyprBlurSize !== undefined)
            HyprlandService.hyprBlurSize = Number(s.hyprBlurSize);
        if (s.hyprBlurPasses !== undefined)
            HyprlandService.hyprBlurPasses = Number(s.hyprBlurPasses);
        if (s.hyprBlurXray !== undefined)
            HyprlandService.hyprBlurXray = Boolean(s.hyprBlurXray);
        if (s.hyprShadow !== undefined)
            HyprlandService.hyprShadow = Boolean(s.hyprShadow);
        if (s.hyprActiveOpacity !== undefined)
            HyprlandService.hyprActiveOpacity = Number(s.hyprActiveOpacity);
        if (s.hyprInactiveOpacity !== undefined)
            HyprlandService.hyprInactiveOpacity = Number(s.hyprInactiveOpacity);
        if (s.enableAnimations !== undefined)
            HyprlandService.enableAnimations = Boolean(s.enableAnimations);
        if (s.animationSpeedFactor !== undefined)
            HyprlandService.animationSpeedFactor = Number(s.animationSpeedFactor);

        HyprlandService.applyHyprlandSettings();
        SettingsService.scheduleHyprRiceSync();
        if (SettingsService.matugenSchemeType !== prevScheme || SettingsService.matugenContrast !== prevContrast)
            schemeReapplyTimer.restart();
        riceProfileStatus = "Applied '" + profile.name + "' rice profile.";
    }

    function updatePresets(raw) {
        try {
            const items = JSON.parse(raw || "[]");
            root.savedPresets = Array.isArray(items) ? items : [];
        } catch (error) {
            root.statusText = "Could not read saved palettes: " + error;
        }
    }

    Component.onCompleted: {
        syncDraft();
        reloadPresets();
        reloadRiceProfiles();
        reloadAppTemplates();
        paletteTokensProcess.running = true;
    }

    Connections {
        target: Theme
        function onThemeApplied() {
            if (!bgDialog.visible && !fgDialog.visible && !accentDialog.visible && !complementDialog.visible)
                root.syncDraft();
        }
    }

    Process {
        id: presetListProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "list"]
        stdout: StdioCollector { id: presetListOutput }
        stderr: StdioCollector { id: presetListError }
        onExited: function(exitCode) {
            if (exitCode === 0)
                root.updatePresets(presetListOutput.text);
            else
                root.statusText = presetListError.text || "Could not load saved palettes.";
        }
    }

    property string presetActionMode: ""
    Process {
        id: presetActionProcess

        command: []
        stdout: StdioCollector { id: presetActionOutput }
        stderr: StdioCollector { id: presetActionError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                if (root.presetActionMode === "delete")
                    root.statusText = "Palette deleted.";
                else if (root.presetActionMode === "export")
                    root.statusText = "Palette exported.";
                else if (root.presetActionMode === "import")
                    root.statusText = "Palette imported.";
                else
                    root.statusText = "Palette saved.";
                if (root.presetActionMode === "save")
                    root.presetName = "";
                if (root.presetActionMode !== "export")
                    root.reloadPresets();
            } else {
                root.statusText = presetActionError.text || "Palette operation failed.";
            }
        }
    }

    Process {
        id: riceProfileListProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/system/rice_profile_manager.py", "list"]
        stdout: StdioCollector { id: riceProfileListOutput }
        stderr: StdioCollector { id: riceProfileListError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse(riceProfileListOutput.text || "[]");
                    root.riceProfiles = Array.isArray(parsed) ? parsed : [];
                } catch (err) {
                    root.riceProfileStatus = "Could not load rice profiles.";
                }
            } else {
                root.riceProfileStatus = riceProfileListError.text || "Could not load rice profiles.";
            }
        }
    }

    Process {
        id: riceProfileActionProcess

        command: []
        stdout: StdioCollector { id: riceProfileActionOutput }
        stderr: StdioCollector { id: riceProfileActionError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                if (root.riceProfileActionMode === "delete") {
                    root.riceProfileStatus = "Rice profile deleted.";
                } else {
                    root.riceProfileName = "";
                    root.riceProfileStatus = "Saved current rice profile.";
                }
                root.reloadRiceProfiles();
            } else {
                root.riceProfileStatus = riceProfileActionError.text.trim() || "Rice profile update failed.";
            }
        }
    }

    Process {
        id: appTemplateListProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/template_engine.py", "list"]
        stdout: StdioCollector { id: appTemplateListOutput }
        stderr: StdioCollector { id: appTemplateListError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse(appTemplateListOutput.text || "[]");
                    root.appTemplates = Array.isArray(parsed) ? parsed : [];
                } catch (err) {
                    root.appTemplateStatus = "Could not parse dynamic app templates.";
                }
            } else {
                root.appTemplateStatus = appTemplateListError.text.trim() || "Could not load app templates.";
            }
        }
    }

    Process {
        id: paletteTokensProcess

        command: ["python3", Quickshell.shellDir + "/Scripts/theme/template_engine.py", "palette-tokens"]
        stdout: StdioCollector { id: paletteTokensOutput }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                try {
                    const parsed = JSON.parse(paletteTokensOutput.text || "[]");
                    if (Array.isArray(parsed) && parsed.length > 0)
                        root.paletteTokens = parsed;
                } catch (err) {}
            }
        }
    }

    Process {
        id: appTemplateActionProcess

        command: []
        stdout: StdioCollector { id: appTemplateActionOutput }
        stderr: StdioCollector { id: appTemplateActionError }
        onExited: function(exitCode) {
            if (exitCode === 0) {
                const rawOut = appTemplateActionOutput.text.trim();
                try {
                    const parsed = JSON.parse(rawOut);
                    if (parsed && parsed.results) {
                        const keys = Object.keys(parsed.results);
                        if (keys.length === 1) {
                            const info = parsed.results[keys[0]];
                            root.appTemplateStatus = keys[0] + ": " + (info.detail || info.status);
                        } else {
                            root.appTemplateStatus = "Applied app templates.";
                        }
                    } else {
                        root.appTemplateStatus = rawOut || "Updated.";
                    }
                } catch (e) {
                    root.appTemplateStatus = rawOut || "Updated.";
                }
                root.reloadAppTemplates();
            } else {
                root.appTemplateStatus = appTemplateActionError.text.trim() || "Template action failed.";
            }
        }
    }

    Process {
        id: openTemplatesFolderProc

        command: [
            "bash",
            "-c",
            "mkdir -p \"$1\" && xdg-open \"$1\" >/dev/null 2>&1 &",
            "veyra-open-templates",
            XdgPaths.dataDir + "/templates"
        ]
    }

    ColorDialog { id: bgDialog; title: "Background color"; selectedColor: root.draftBg; onAccepted: root.draftBg = selectedColor }
    ColorDialog { id: fgDialog; title: "Foreground color"; selectedColor: root.draftFg; onAccepted: root.draftFg = selectedColor }
    ColorDialog { id: accentDialog; title: "Accent color"; selectedColor: root.draftAccent; onAccepted: root.draftAccent = selectedColor }
    ColorDialog { id: complementDialog; title: "Complementary accent"; selectedColor: root.draftComplementary; onAccepted: root.draftComplementary = selectedColor }

    FileDialog {
        id: importPaletteDialog

        title: "Import Veyra palette"
        fileMode: FileDialog.OpenFile
        nameFilters: ["Veyra palette (*.json)", "JSON files (*.json)"]
        onAccepted: {
            root.presetActionMode = "import";
            presetActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "import", selectedFile.toLocalFile()];
            presetActionProcess.running = true;
        }
    }

    FileDialog {
        id: exportPaletteDialog

        title: "Export Veyra palette"
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: ["Veyra palette (*.json)", "JSON files (*.json)"]
        onAccepted: root.exportCurrentPalette(selectedFile.toLocalFile())
    }

    stickyHeader: SettingsSubTabBar {
        currentTab: root.activeSubTab
        tabs: [
            { id: "palette", label: "Palette", icon: "pixel-palette" },
            { id: "rice", label: "Rice Profiles", icon: "pixel-layers", badge: root.riceProfiles.length > 0 ? String(root.riceProfiles.length) : "" },
            { id: "templates", label: "App Templates", icon: "pixel-apps", badge: root.appTemplates.length > 0 ? (root.enabledAppTemplateCount + "/" + root.appTemplates.length) : "" },
            { id: "editor", label: "Custom & Saved", icon: "pixel-sliders", badge: root.savedPresets.length > 0 ? String(root.savedPresets.length) : "" }
        ]
        onTabSelected: (tabId) => {
            root.activeSubTab = tabId;
            root.resetScroll();
        }
    }

    // ── Sub-Tab 1: Palette ──────────────────────────────────────────────────────
    SettingsBentoGrid {
        id: paletteGrid

        subTabKey: "palette"
        visible: root.activeSubTab === "palette"

        BentoCard {
            Layout.columnSpan: paletteGrid.columns
            eyebrow: Theme.generateFromWallpaper ? "DYNAMIC WALLPAPER PALETTE" : "MANUAL PALETTE"
            title: Theme.currentScheme || "Custom"
            subtitle: (root.schemeTypeNames[SettingsService.matugenSchemeType] || "Auto") + " · " + root.contrastName(SettingsService.matugenContrast) + " contrast"
            icon: "pixel-palette"

            headerActions: [
                VeyraButton {
                    text: "Regenerate"
                    enabled: WallpaperManager.currentWallpaperPath !== ""
                    onClicked: Theme.generateTheme(WallpaperManager.currentWallpaperPath)
                }
            ]

            GridLayout {
                Layout.fillWidth: true
                columns: width >= 560 ? 4 : 2
                columnSpacing: Constants.sizeSm
                rowSpacing: Constants.sizeSm

                Repeater {
                    model: [
                        { label: "Surface", swatch: Theme.opaqueBg },
                        { label: "Text", swatch: Theme.fg },
                        { label: "Primary", swatch: Theme.accent },
                        { label: "Complementary", swatch: Theme.accentComplementary }
                    ]

                    delegate: Card {
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        implicitHeight: swatchCardCol.implicitHeight + Constants.sizeSm * 2 + Tokens.buttonShadowOffset
                        contentPadding: Constants.sizeSm
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: Tokens.outlineSubtle

                        ColumnLayout {
                            id: swatchCardCol

                            anchors.fill: parent
                            spacing: Constants.sizeXs

                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                radius: Tokens.radiusSm
                                color: modelData.swatch
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineContrast
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: modelData.label
                                customSize: Constants.sizeXs + 1
                                font.weight: Font.Bold
                                color: Tokens.textPrimary
                                elide: Text.ElideRight
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: String(modelData.swatch).toUpperCase()
                                customSize: Constants.sizeXs
                                font.features: ({ "tnum": 1 })
                                color: Tokens.textMuted
                                elide: Text.ElideRight
                            }
                        }
                    }
                }
            }

            GridLayout {
                visible: Boolean(Theme.wallpaperColors && Theme.wallpaperColors.dark && Theme.wallpaperColors.light)
                Layout.fillWidth: true
                columns: width >= 520 ? 2 : 1
                columnSpacing: Constants.sizeSm
                rowSpacing: Constants.sizeSm

                Repeater {
                    model: [
                        { label: "Dark Palette", icon: "pixel-moon", isDarkVariant: true, data: Theme.wallpaperColors ? Theme.wallpaperColors.dark : null },
                        { label: "Light Palette", icon: "pixel-sun", isDarkVariant: false, data: Theme.wallpaperColors ? Theme.wallpaperColors.light : null }
                    ]

                    delegate: Item {
                        id: variantCard

                        required property var modelData
                        readonly property bool isCurrent: Boolean(modelData.data) && (
                            (Theme.generateFromWallpaper && Theme.isDark === modelData.isDarkVariant)
                            || String(Theme.opaqueBg).toLowerCase() === String(modelData.data.bg || "").toLowerCase()
                        )

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        implicitHeight: 54 + Tokens.buttonShadowOffset

                        Rectangle {
                            z: 0
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            z: 1
                            x: 0
                            y: variantMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: variantCard.isCurrent
                                ? Tokens.surfaceAccentWarm
                                : (variantMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2)
                            border.width: Tokens.outlineWidth
                            border.color: variantCard.isCurrent || variantMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Constants.sizeSm + 2
                                anchors.rightMargin: Constants.sizeSm + 2
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 28
                                    Layout.preferredHeight: 28
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: variantCard.isCurrent ? Tokens.accent : Tokens.surface1
                                    border.width: Tokens.outlineWidth
                                    border.color: variantCard.isCurrent ? Tokens.outlineContrast : Tokens.outlineSubtle

                                    SvgIcon {
                                        anchors.centerIn: parent
                                        icon: variantCard.modelData.icon
                                        crisp: true
                                        iconSize: 14
                                        flat: true
                                        iconColor: variantCard.isCurrent ? Tokens.surface0 : Tokens.textMuted
                                    }
                                }

                                ThemedText {
                                    text: variantCard.modelData.label
                                    customSize: Constants.sizeSm
                                    font.weight: Font.Bold
                                    color: variantCard.isCurrent ? Tokens.accent : Tokens.textPrimary
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Row {
                                    spacing: 5
                                    Layout.alignment: Qt.AlignVCenter

                                    Repeater {
                                        model: variantCard.modelData.data ? [variantCard.modelData.data.bg, variantCard.modelData.data.fg, variantCard.modelData.data.accent, variantCard.modelData.data.accentComplementary] : []

                                        delegate: Rectangle {
                                            required property string modelData

                                            width: 18
                                            height: 18
                                            radius: 5
                                            color: modelData
                                            border.width: Tokens.outlineWidth
                                            border.color: Tokens.outlineContrast
                                        }
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: variantMouse

                            z: 2
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.applyWallpaperVariant(variantCard.modelData.isDarkVariant)
                        }
                    }
                }
            }
        }

        AppGroup {
            Layout.columnSpan: paletteGrid.columns
            title: "Wallpaper Palette"
            icon: "pixel-picture"
            summary: (root.schemeTypeNames[SettingsService.matugenSchemeType] || "Auto") + " · " + root.contrastName(SettingsService.matugenContrast)
            collapsible: false
            columns: paletteGrid.columns
            showDividers: false

            SettingToggle {
                label: "Dynamic Colors"
                description: "Regenerate the palette when the wallpaper changes."
                checked: Theme.generateFromWallpaper
                onToggled: (checked) => {
                    Theme.generateFromWallpaper = checked;
                    Theme.saveScheme();
                    if (checked && WallpaperManager.currentWallpaperPath !== "")
                        Theme.generateTheme(WallpaperManager.currentWallpaperPath);
                }
            }

            ThemedSelect {
                label: "Material You Scheme Style"
                description: "Changes how colors are derived across Quickshell, Hyprland, terminals, GTK/Qt, and apps."
                model: root.schemeTypeChoices
                textMap: root.schemeTypeNames
                currentIndex: root.schemeTypeIndex(SettingsService.matugenSchemeType)
                defaultIndex: 0
                onActivated: (index) => {
                    const chosen = root.schemeTypeChoices[index] || "auto";
                    SettingsService.matugenSchemeType = chosen;
                    root.statusText = "Switched scheme style to " + (root.schemeTypeNames[chosen] || chosen) + ".";
                    schemeReapplyTimer.restart();
                }
            }

            SettingSegmented {
                Layout.columnSpan: paletteGrid.columns
                label: "Palette Contrast"
                description: "Adjust tonal contrast across Quickshell and all themed apps."
                model: root.contrastOptions
                currentValue: root.snappedContrast(SettingsService.matugenContrast)
                defaultValue: 0.0
                onActivated: (value) => {
                    SettingsService.matugenContrast = Number(value);
                    root.statusText = "Updated palette contrast to " + Number(value).toFixed(1) + ".";
                    schemeReapplyTimer.restart();
                }
            }
        }
    }

    // ── Sub-Tab 2: Rice Profiles ────────────────────────────────────────────────
    SettingsBentoGrid {
        id: riceGrid

        subTabKey: "rice"
        visible: root.activeSubTab === "rice"

        AppGroup {
            Layout.columnSpan: riceGrid.columns
            title: "Rice Profiles"
            icon: "pixel-layers"
            summary: root.riceProfiles.length + " profiles"
            collapsible: false
            showDividers: false

            ThemedText {
                Layout.fillWidth: true
                text: "Switch your bar layout, borders, gaps, blur, opacity, terminal alpha, and scheme style together in one click."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
                wrapMode: Text.WordWrap
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraTextField {
                    id: riceProfileNameField

                    Layout.fillWidth: true
                    placeholderText: "Name current rice setup…"
                    showSubmitHint: false
                    Component.onCompleted: text = root.riceProfileName
                    onTextChanged: {
                        if (root.riceProfileName !== text)
                            root.riceProfileName = text;
                    }

                    Connections {
                        target: root
                        function onRiceProfileNameChanged() {
                            if (riceProfileNameField.text !== root.riceProfileName)
                                riceProfileNameField.text = root.riceProfileName;
                        }
                    }
                }

                VeyraButton {
                    variant: "primary"
                    text: "Save Profile"
                    enabled: root.riceProfileName.trim() !== "" && !riceProfileActionProcess.running
                    onClicked: root.saveRiceProfile()
                }
            }

            SettingsBentoGrid {
                Layout.fillWidth: true
                visible: root.riceProfiles.length > 0

                Repeater {
                    model: root.riceProfiles

                    delegate: Card {
                        required property var modelData

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: riceCardCol.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Constants.sizeMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: modelData.builtin ? Tokens.outlineStrong : Tokens.outlineSubtle

                        ColumnLayout {
                            id: riceCardCol

                            anchors.fill: parent
                            spacing: Constants.sizeSm

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeXs

                                ThemedText {
                                    Layout.fillWidth: true
                                    text: modelData.name
                                    customSize: Constants.sizeSm
                                    font.family: Tokens.displayFontFamily
                                    font.weight: Font.Bold
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                }

                                Rectangle {
                                    implicitWidth: riceTypeLbl.implicitWidth + Constants.sizeSm * 2
                                    implicitHeight: 18
                                    radius: Tokens.radiusSm
                                    color: modelData.builtin ? Tokens.surfaceAccentWarm : Tokens.surface1
                                    border.width: Tokens.outlineWidth
                                    border.color: modelData.builtin ? Tokens.outlineActive : Tokens.outlineSubtle

                                    ThemedText {
                                        id: riceTypeLbl

                                        anchors.centerIn: parent
                                        text: modelData.builtin ? "Built-in" : "Custom"
                                        customSize: Constants.sizeXs
                                        font.family: Tokens.displayFontFamily
                                        font.weight: Font.Bold
                                        color: modelData.builtin ? Tokens.accent : Tokens.textMuted
                                    }
                                }
                            }

                            ThemedText {
                                Layout.fillWidth: true
                                text: modelData.summary || ""
                                customSize: Constants.sizeXs
                                color: Tokens.textMuted
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeXs

                                Item { Layout.fillWidth: true }

                                VeyraButton {
                                    variant: "primary"
                                    implicitHeight: 32
                                    text: "Apply"
                                    onClicked: root.applyRiceProfile(modelData)
                                }

                                VeyraButton {
                                    variant: "danger"
                                    implicitHeight: 32
                                    visible: !modelData.builtin
                                    text: "Delete"
                                    onClicked: {
                                        deleteRiceProfileDialog.profileId = modelData.id;
                                        deleteRiceProfileDialog.profileName = modelData.name;
                                        deleteRiceProfileDialog.open();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ThemedText {
                text: root.riceProfileStatus
                visible: text !== ""
                customSize: Constants.sizeXs + 1
                color: Tokens.accent
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }

        AppGroup {
            Layout.columnSpan: riceGrid.columns
            title: "Pixel Art & Indie Extras"
            icon: "pixel-sparkles"
            summary: (SettingsService.pixelModeEnabled ? "Pixel UI on" : "Standard UI")
            collapsible: false

            SettingToggle {
                label: "Pixel Shiero (Bar Companion)"
                description: "Show a tiny 24x24 pixel tabby cat on the bar that reacts to Eco mode, media playback, and system load."
                checked: SettingsService.pixelShieroEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.pixelShieroEnabled = checked
            }

            SettingToggle {
                label: "Boss Arena Transition (SUPER + G)"
                description: "Play a retro chime and show a crisp HUD banner on entering Gaming mode, plus survival duration on exit."
                checked: SettingsService.bossArenaBannerEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.bossArenaBannerEnabled = checked
            }

            SettingSpinBox {
                label: "Boss Arena Banner Duration"
                description: "How long the 'ENTERING ARENA' HUD banner stays on screen after pressing SUPER + G."
                from: 0.5
                to: 10.0
                stepSize: 0.5
                decimals: 1
                value: SettingsService.bossArenaBannerDuration
                defaultValue: 2.0
                suffix: "s"
                enabled: SettingsService.bossArenaBannerEnabled
                onMoved: (val) => {
                    SettingsService.bossArenaBannerDuration = Math.max(0.5, Math.min(10.0, Math.round(val * 10) / 10));
                }
            }

            SettingToggle {
                label: "Launcher Pixel Clerk (SUPER + Space)"
                description: "Add a reactive 24x24 pixel shopkeeper to the App Launcher header that responds to =math, >cmd, :emoji, and idle browsing."
                checked: SettingsService.launcherNpcEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.launcherNpcEnabled = checked
            }

            SettingToggle {
                label: "Veyra Pixel UI Mode"
                description: "Switch Veyra to crisp 0px corners, stepped 9-slice accent borders, RPG segmented progress bars, and pixel display headers."
                checked: SettingsService.pixelModeEnabled
                defaultValue: false
                onToggled: (checked) => SettingsService.pixelModeEnabled = checked
            }

            SettingToggle {
                label: "Synced Lyrics Strip"
                description: "Fetch and display live synced lyrics (via LRCLIB) in the Music popup and above Desktop CAVA."
                checked: SettingsService.lyricsEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.lyricsEnabled = checked
            }

            SettingToggle {
                label: "Gaming Bar GPU Telemetry"
                description: "Show a compact GPU utilization and temperature pill in the Gaming workspace bar."
                checked: SettingsService.gamingBarTelemetryEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.gamingBarTelemetryEnabled = checked
            }

            SettingToggle {
                label: "Bar Keyboard Layout Badge"
                description: "Show a clickable EN / ع indicator on the bar when multiple keyboard layouts are enabled."
                checked: SettingsService.barKbLayoutBadgeEnabled
                defaultValue: true
                onToggled: (checked) => SettingsService.barKbLayoutBadgeEnabled = checked
            }

            SettingToggle {
                label: "Mute UI SFX in Game Mode"
                description: "Silence UI clicks and chimes while Game Mode is active (Boss Arena chimes still play)."
                checked: SettingsService.uiSoundsMuteInGame
                defaultValue: true
                onToggled: (checked) => SettingsService.uiSoundsMuteInGame = checked
            }

            SettingToggle {
                label: "Mute UI SFX During Media"
                description: "Silence UI clicks and chimes while music or video is actively playing."
                checked: SettingsService.uiSoundsMuteInMedia
                defaultValue: false
                onToggled: (checked) => SettingsService.uiSoundsMuteInMedia = checked
            }
        }
    }

    // ── Sub-Tab 3: App Templates ────────────────────────────────────────────────
    SettingsBentoGrid {
        id: templatesGrid

        subTabKey: "templates"
        visible: root.activeSubTab === "templates"

        AppGroup {
            id: dynamicAppThemesGroup

            Layout.columnSpan: templatesGrid.columns
            title: "Dynamic App Themes"
            icon: "pixel-apps"
            summary: root.enabledAppTemplateCount + " / " + root.appTemplates.length + " active"
            collapsible: false
            showDividers: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                ThemedText {
                    Layout.fillWidth: true
                    text: "Built-in and community templates rendered from the active Veyra/Matugen palette. Customize which palette token feeds each slot."
                    customSize: Constants.sizeXs + 1
                    color: Tokens.textMuted
                    wrapMode: Text.WordWrap
                }

                VeyraButton {
                    implicitHeight: 34
                    text: "Open Templates Folder"
                    onClicked: root.openTemplatesFolder()
                }

                VeyraButton {
                    variant: "ghost"
                    implicitHeight: 34
                    text: "Refresh"
                    enabled: !appTemplateListProcess.running
                    onClicked: root.reloadAppTemplates()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Tokens.spaceSm

                Repeater {
                    model: root.appTemplates

                    delegate: Card {
                        id: appTplCard

                        required property var modelData
                        readonly property var mappingSlots: Object.keys(modelData.defaultMappings || {}).sort()
                        readonly property int overrideCount: Object.keys(modelData.overrides || {}).length
                        property bool mappingsOpen: false

                        Layout.fillWidth: true
                        implicitHeight: appTplCol.implicitHeight + Tokens.spaceMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Tokens.spaceMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: modelData.enabled ? Tokens.outlineActive : Tokens.outlineSubtle

                        ColumnLayout {
                            id: appTplCol

                            anchors.fill: parent
                            spacing: Tokens.spaceSm

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Tokens.spaceSm

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.spaceXs

                                        ThemedText {
                                            text: appTplCard.modelData.name || appTplCard.modelData.id
                                            customSize: Constants.sizeSm
                                            font.weight: Font.Bold
                                            color: Tokens.textPrimary
                                            elide: Text.ElideRight
                                        }

                                        Rectangle {
                                            implicitWidth: srcBadgeLbl.implicitWidth + Tokens.spaceSm * 2
                                            implicitHeight: 18
                                            radius: Tokens.radiusSm
                                            color: appTplCard.modelData.builtin ? Tokens.surfaceAccentWarm : Tokens.surface1
                                            border.width: Tokens.outlineWidth
                                            border.color: appTplCard.modelData.builtin ? Tokens.outlineActive : Tokens.outlineSubtle

                                            ThemedText {
                                                id: srcBadgeLbl

                                                anchors.centerIn: parent
                                                text: appTplCard.modelData.builtin ? "Built-in" : "Community"
                                                customSize: Constants.sizeXs
                                                font.weight: Font.Bold
                                                color: appTplCard.modelData.builtin ? Tokens.accent : Tokens.textMuted
                                            }
                                        }

                                        Rectangle {
                                            visible: appTplCard.overrideCount > 0
                                            implicitWidth: ovBadgeLbl.implicitWidth + Tokens.spaceSm * 2
                                            implicitHeight: 18
                                            radius: Tokens.radiusSm
                                            color: Tokens.surfaceAccentWarm
                                            border.width: Tokens.outlineWidth
                                            border.color: Tokens.outlineActive

                                            ThemedText {
                                                id: ovBadgeLbl

                                                anchors.centerIn: parent
                                                text: appTplCard.overrideCount + " custom"
                                                customSize: Constants.sizeXs
                                                font.weight: Font.Bold
                                                color: Tokens.accent
                                            }
                                        }

                                        Item { Layout.fillWidth: true }
                                    }

                                    ThemedText {
                                        Layout.fillWidth: true
                                        visible: (appTplCard.modelData.description || "") !== ""
                                        text: appTplCard.modelData.description || ""
                                        customSize: Constants.sizeXs + 1
                                        color: Tokens.textMuted
                                        elide: Text.ElideRight
                                    }
                                }

                                VeyraButton {
                                    visible: appTplCard.mappingSlots.length > 0
                                    variant: "ghost"
                                    implicitHeight: 32
                                    text: appTplCard.mappingsOpen ? "Hide Mappings" : "Mappings (" + appTplCard.mappingSlots.length + ")"
                                    onClicked: appTplCard.mappingsOpen = !appTplCard.mappingsOpen
                                }

                                VeyraButton {
                                    implicitHeight: 32
                                    text: "Apply Now"
                                    enabled: !appTemplateActionProcess.running
                                    onClicked: root.applyAppTemplateNow(appTplCard.modelData)
                                }

                                Switch {
                                    id: tplSwitch

                                    checked: Boolean(appTplCard.modelData.enabled)
                                    onToggled: root.toggleAppTemplate(appTplCard.modelData, checked)
                                    implicitWidth: 48
                                    implicitHeight: 28

                                    HoverHandler { cursorShape: Qt.PointingHandCursor }

                                    indicator: Item {
                                        implicitWidth: 48
                                        implicitHeight: 28

                                        Rectangle {
                                            x: 0
                                            y: 2
                                            width: parent.width
                                            height: 26
                                            radius: 13
                                            color: Tokens.hardShadowColor
                                        }

                                        Rectangle {
                                            x: 0
                                            y: tplSwitch.pressed ? 1 : 0
                                            width: parent.width
                                            height: 26
                                            radius: 13
                                            color: tplSwitch.checked ? Tokens.accent : Tokens.surface1
                                            border.width: Tokens.outlineWidth
                                            border.color: tplSwitch.checked ? Tokens.outlineContrast : Tokens.outlineStrong

                                            Rectangle {
                                                x: tplSwitch.checked ? parent.width - width - 4 : 4
                                                y: (parent.height - height) / 2
                                                width: tplSwitch.pressed ? 21 : 18
                                                height: 18
                                                radius: 9
                                                color: tplSwitch.checked ? Tokens.surface0 : Tokens.textPrimary
                                                border.width: 2
                                                border.color: Tokens.outlineContrast

                                                Behavior on x { NumberAnimation { duration: Constants.animFast; easing.type: Easing.OutCubic } }
                                            }

                                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                                        }
                                    }
                                }
                            }

                            // Per-template configurable color mapping override panel
                            Rectangle {
                                visible: appTplCard.mappingsOpen && appTplCard.mappingSlots.length > 0
                                Layout.fillWidth: true
                                implicitHeight: mappingCol.implicitHeight + Tokens.spaceSm * 2
                                radius: Tokens.radiusMd
                                color: Tokens.surface1
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineSubtle

                                ColumnLayout {
                                    id: mappingCol

                                    anchors.fill: parent
                                    anchors.margins: Tokens.spaceSm
                                    spacing: Tokens.spaceXs

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Tokens.spaceXs

                                        ThemedText {
                                            Layout.fillWidth: true
                                            text: "Color Token Overrides"
                                            customSize: Constants.sizeXs + 1
                                            font.weight: Font.Bold
                                            color: Tokens.textPrimary
                                        }

                                        VeyraButton {
                                            visible: appTplCard.overrideCount > 0
                                            variant: "danger"
                                            implicitHeight: 28
                                            text: "Reset Overrides"
                                            enabled: !appTemplateActionProcess.running
                                            onClicked: root.resetAppTemplateMappings(appTplCard.modelData)
                                        }
                                    }

                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: width >= 540 ? 2 : 1
                                        columnSpacing: Tokens.spaceSm
                                        rowSpacing: Tokens.spaceXs

                                        Repeater {
                                            model: appTplCard.mappingSlots

                                            delegate: RowLayout {
                                                id: slotRow

                                                required property string modelData
                                                readonly property string effectiveToken: (appTplCard.modelData.effectiveMappings && appTplCard.modelData.effectiveMappings[modelData])
                                                    ? appTplCard.modelData.effectiveMappings[modelData]
                                                    : ((appTplCard.modelData.defaultMappings && appTplCard.modelData.defaultMappings[modelData]) || modelData)

                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                Layout.preferredWidth: 1
                                                spacing: Tokens.spaceXs

                                                Rectangle {
                                                    Layout.preferredWidth: 14
                                                    Layout.preferredHeight: 14
                                                    radius: 4
                                                    color: root.previewColorForToken(slotRow.effectiveToken)
                                                    border.width: Tokens.outlineWidth
                                                    border.color: Tokens.outlineContrast
                                                }

                                                ThemedText {
                                                    Layout.preferredWidth: 120
                                                    text: slotRow.modelData
                                                    customSize: Constants.sizeXs + 1
                                                    color: Tokens.textPrimary
                                                    elide: Text.ElideRight
                                                }

                                                ComboBox {
                                                    id: tokenCombo

                                                    Layout.fillWidth: true
                                                    implicitHeight: 28
                                                    model: root.paletteTokens
                                                    currentIndex: Math.max(0, root.paletteTokens.indexOf(slotRow.effectiveToken))
                                                    onActivated: (idx) => {
                                                        const chosen = root.paletteTokens[idx];
                                                        if (chosen && chosen !== slotRow.effectiveToken)
                                                            root.setAppTemplateMapping(appTplCard.modelData, slotRow.modelData, chosen);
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

            ThemedText {
                visible: root.appTemplates.length === 0
                text: "No app templates found. Place community templates under ~/.local/share/veyra/templates/<id>/."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
            }

            ThemedText {
                text: root.appTemplateStatus
                visible: text !== ""
                customSize: Constants.sizeXs + 1
                color: Tokens.accent
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
    }

    // ── Sub-Tab 4: Custom & Saved ───────────────────────────────────────────────
    SettingsBentoGrid {
        id: editorGrid

        subTabKey: "editor"
        visible: root.activeSubTab === "editor"

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Custom Color Editor"
            icon: "pixel-palette"
            summary: Theme.currentScheme || "Custom"
            collapsible: false
            showDividers: false

            GridLayout {
                Layout.fillWidth: true
                columns: width >= 460 ? 2 : 1
                columnSpacing: Constants.sizeSm
                rowSpacing: Constants.sizeSm

                Repeater {
                    model: [
                        { label: "Background", color: root.draftBg, dialog: 0 },
                        { label: "Foreground", color: root.draftFg, dialog: 1 },
                        { label: "Accent", color: root.draftAccent, dialog: 2 },
                        { label: "Complementary", color: root.draftComplementary, dialog: 3 }
                    ]

                    delegate: Item {
                        id: editorSwatchCard

                        required property var modelData

                        function openPicker() {
                            if (modelData.dialog === 0) bgDialog.open();
                            else if (modelData.dialog === 1) fgDialog.open();
                            else if (modelData.dialog === 2) accentDialog.open();
                            else complementDialog.open();
                        }

                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 58 + Tokens.buttonShadowOffset

                        MouseArea {
                            id: swatchMouse

                            z: 0
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: editorSwatchCard.openPicker()
                        }

                        Rectangle {
                            z: 0
                            x: 0
                            y: Tokens.buttonShadowOffset
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: Tokens.hardShadowColor
                        }

                        Rectangle {
                            z: 1
                            x: 0
                            y: swatchMouse.pressed ? Tokens.pressShiftY : 0
                            width: parent.width
                            height: Math.max(0, parent.height - Tokens.buttonShadowOffset)
                            radius: Tokens.radiusMd
                            color: swatchMouse.containsMouse ? Tokens.surfaceAccentWarm : Tokens.surface2
                            border.width: Tokens.outlineWidth
                            border.color: swatchMouse.containsMouse ? Tokens.outlineActive : Tokens.outlineSubtle

                            Behavior on y { NumberAnimation { duration: Tokens.pressDuration; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: Constants.animFast } }
                            Behavior on border.color { ColorAnimation { duration: Constants.animFast } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: Constants.sizeSm + 2
                                anchors.rightMargin: Constants.sizeSm
                                spacing: Constants.sizeSm

                                Rectangle {
                                    Layout.preferredWidth: 30
                                    Layout.preferredHeight: 30
                                    Layout.alignment: Qt.AlignVCenter
                                    radius: Tokens.radiusSm
                                    color: modelData.color
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineContrast
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    spacing: 1

                                    ThemedText {
                                        text: modelData.label
                                        customSize: Constants.sizeXs + 2
                                        font.weight: Font.Bold
                                        color: Tokens.textPrimary
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }

                                    ThemedText {
                                        text: String(modelData.color).toUpperCase()
                                        customSize: Constants.sizeXs
                                        font.features: ({ "tnum": 1 })
                                        color: Tokens.textMuted
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                VeyraButton {
                                    Layout.alignment: Qt.AlignVCenter
                                    implicitWidth: 56
                                    implicitHeight: 30
                                    text: "Edit"
                                    onClicked: editorSwatchCard.openPicker()
                                }
                            }
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: 108 + Tokens.buttonShadowOffset

                Rectangle {
                    z: 0
                    x: 0
                    y: Tokens.buttonShadowOffset
                    width: parent.width
                    height: 108
                    radius: Tokens.radiusLg
                    color: Tokens.hardShadowColor
                }

                Rectangle {
                    z: 1
                    x: 0
                    y: 0
                    width: parent.width
                    height: 108
                    radius: Tokens.radiusLg
                    color: root.draftBg
                    border.color: root.draftAccent
                    border.width: Tokens.outlineWidth

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: Constants.sizeMd
                        spacing: Constants.sizeXs

                        // Tiny mock top capsule hint
                        Row {
                            Layout.alignment: Qt.AlignHCenter
                            spacing: 5
                            opacity: 0.92

                            Rectangle {
                                width: 24
                                height: 6
                                radius: 3
                                color: root.draftAccent
                            }

                            Rectangle {
                                width: 44
                                height: 6
                                radius: 3
                                color: Qt.rgba(root.draftFg.r, root.draftFg.g, root.draftFg.b, 0.25)
                            }

                            Rectangle {
                                width: 18
                                height: 6
                                radius: 3
                                color: root.draftComplementary
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: Constants.sizeMd

                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 2

                                ThemedText {
                                    text: "Veyra Preview"
                                    color: root.draftFg
                                    customSize: Constants.sizeMd + 1
                                    font.bold: true
                                    Layout.fillWidth: true
                                }

                                ThemedText {
                                    text: "Your custom palette in action"
                                    color: Qt.rgba(root.draftFg.r, root.draftFg.g, root.draftFg.b, 0.72)
                                    customSize: Constants.sizeXs + 2
                                    Layout.fillWidth: true
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 82
                                Layout.preferredHeight: 34
                                Layout.alignment: Qt.AlignVCenter
                                radius: Tokens.radiusMd
                                color: root.draftAccent
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineContrast

                                ThemedText {
                                    anchors.centerIn: parent
                                    text: "Accent"
                                    color: root.draftBg
                                    customSize: Constants.sizeXs + 2
                                    font.bold: true
                                }
                            }

                            Rectangle {
                                Layout.preferredWidth: 28
                                Layout.preferredHeight: 28
                                Layout.alignment: Qt.AlignVCenter
                                radius: 14
                                color: root.draftComplementary
                                border.width: Tokens.outlineWidth
                                border.color: Tokens.outlineContrast
                            }
                        }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraButton { variant: "primary"; text: "Apply Palette"; onClicked: root.applyDraft() }
                VeyraButton { text: "Discard Changes"; onClicked: root.syncDraft() }
                Item { Layout.fillWidth: true }
            }
        }

        AppGroup {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: "Saved Palettes"
            icon: "pixel-layers"
            summary: root.savedPresets.length + " saved"
            collapsible: false
            showDividers: false

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraButton { text: "Import JSON"; onClicked: importPaletteDialog.open() }
                VeyraButton { text: "Export Current"; onClicked: exportPaletteDialog.open() }
                Item { Layout.fillWidth: true }

                ThemedText {
                    text: root.savedPresets.length + " saved"
                    customSize: Constants.sizeXs + 1
                    font.features: ({ "tnum": 1 })
                    color: Tokens.textMuted
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm

                VeyraTextField {
                    id: presetNameField

                    Layout.fillWidth: true
                    placeholderText: "Name this palette…"
                    showSubmitHint: false
                    Component.onCompleted: text = root.presetName
                    onTextChanged: {
                        if (root.presetName !== text)
                            root.presetName = text;
                    }

                    Connections {
                        target: root
                        function onPresetNameChanged() {
                            if (presetNameField.text !== root.presetName)
                                presetNameField.text = root.presetName;
                        }
                    }
                }

                VeyraButton { variant: "primary"; text: "Save Palette"; enabled: root.presetName.trim() !== "" && !presetActionProcess.running; onClicked: root.savePreset() }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Constants.sizeSm
                visible: root.savedPresets.length > 0

                Repeater {
                    model: root.savedPresets

                    delegate: Card {
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: presetCardCol.implicitHeight + Constants.sizeMd * 2 + Tokens.buttonShadowOffset
                        contentPadding: Constants.sizeMd
                        cardRadius: Tokens.radiusMd
                        shadowOffset: Tokens.buttonShadowOffset
                        backgroundColor: Tokens.surface2
                        borderColor: Tokens.outlineSubtle

                        ColumnLayout {
                            id: presetCardCol

                            anchors.fill: parent
                            spacing: Constants.sizeSm

                            // Clipped 4-segment color ribbon with crisp 2px outline
                            Item {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 22

                                ClippingRectangle {
                                    anchors.fill: parent
                                    anchors.margins: Tokens.outlineWidth
                                    radius: Math.max(0, Tokens.radiusSm - Tokens.outlineWidth)
                                    color: "transparent"

                                    RowLayout {
                                        anchors.fill: parent
                                        spacing: 0

                                        Repeater {
                                            model: [modelData.bg, modelData.fg, modelData.accent, modelData.accentComplementary]

                                            delegate: Rectangle {
                                                required property string modelData

                                                Layout.fillWidth: true
                                                Layout.fillHeight: true
                                                color: modelData
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    z: 2
                                    anchors.fill: parent
                                    radius: Tokens.radiusSm
                                    color: "transparent"
                                    border.width: Tokens.outlineWidth
                                    border.color: Tokens.outlineContrast
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Constants.sizeXs

                                ThemedText {
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    text: modelData.name
                                    customSize: Constants.sizeSm
                                    font.weight: Font.Bold
                                    color: Tokens.textPrimary
                                    elide: Text.ElideRight
                                }

                                VeyraButton {
                                    implicitHeight: 30
                                    text: "Apply"
                                    onClicked: root.loadPreset(modelData)
                                }

                                VeyraButton {
                                    variant: "danger"
                                    implicitHeight: 30
                                    text: "Delete"
                                    onClicked: {
                                        deleteConfirmDialog.presetId = modelData.id;
                                        deleteConfirmDialog.presetName = modelData.name;
                                        deleteConfirmDialog.open();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            ThemedText {
                visible: root.savedPresets.length === 0
                text: "No saved palettes yet. Apply a custom palette and save it here."
                customSize: Constants.sizeXs + 1
                color: Tokens.textMuted
            }

            ThemedText {
                text: root.statusText
                visible: text !== ""
                customSize: Constants.sizeXs + 1
                color: Tokens.accent
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
    }

    Dialog {
        id: deleteConfirmDialog

        property string presetId: ""
        property string presetName: ""

        anchors.centerIn: Overlay.overlay
        width: 380
        title: "Delete palette?"
        modal: true
        standardButtons: Dialog.Yes | Dialog.No
        onAccepted: root.deletePreset(presetId)
        contentItem: Item {
            implicitWidth: 340
            implicitHeight: deleteConfirmText.implicitHeight + 16

            ThemedText {
                id: deleteConfirmText

                anchors.fill: parent
                anchors.margins: 8
                text: "Delete '" + deleteConfirmDialog.presetName + "'? This cannot be undone."
                color: Tokens.textPrimary
                customSize: 12
                wrapMode: Text.WordWrap
            }
        }
    }

    Dialog {
        id: deleteRiceProfileDialog

        property string profileId: ""
        property string profileName: ""

        anchors.centerIn: Overlay.overlay
        width: 380
        title: "Delete rice profile?"
        modal: true
        standardButtons: Dialog.Yes | Dialog.No
        onAccepted: root.deleteRiceProfile(profileId)
        contentItem: Item {
            implicitWidth: 340
            implicitHeight: deleteRiceProfileText.implicitHeight + 16

            ThemedText {
                id: deleteRiceProfileText

                anchors.fill: parent
                anchors.margins: 8
                text: "Delete '" + deleteRiceProfileDialog.profileName + "'? This cannot be undone."
                color: Tokens.textPrimary
                customSize: 12
                wrapMode: Text.WordWrap
            }
        }
    }
}
