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
    property string appTemplatesSubTab: "installed"
    property string appTemplateSourceFilter: "all"
    property string selectedConfigTemplateId: ""

    property string importTemplateSource: ""
    property string importTemplateName: ""
    property string importTemplateOutput: ""
    property string importTemplateStatus: "Import a Noctalia community-template folder or local template file. Imports start disabled."
    property string importTemplateActionMode: ""
    property string importTemplatePreviewText: ""
    property string _impStdoutText: ""
    property string _impStderrText: ""
    readonly property bool importTemplateActionRunning: importTemplateActionProcess.running

    property var templateCatalogItems: []
    property bool templateCatalogLoaded: false
    property bool templateCatalogLoading: false
    property bool templateCatalogCached: false
    property string templateCatalogError: ""
    property string templateCatalogBusyId: ""
    property string templateCatalogBusyAction: ""
    property string templateCatalogNote: ""
    property string templateCatalogCategory: "all"

    property bool _tcatFetchExited: false
    property int _tcatFetchExitCode: -1
    property bool _tcatFetchStdoutDone: false
    property string _tcatFetchStdoutText: ""
    property string _tcatFetchStderrText: ""
    property bool _tcatFetchDone: false

    property bool _tcatActExited: false
    property int _tcatActExitCode: -1
    property bool _tcatActStdoutDone: false
    property string _tcatActStdoutText: ""
    property string _tcatActStderrText: ""
    property bool _tcatActDone: false

    readonly property var builtinAppTemplates: {
        const out = [];
        for (let i = 0; i < appTemplates.length; i++) {
            if (appTemplates[i] && appTemplates[i].builtin)
                out.push(appTemplates[i]);
        }
        return out;
    }
    readonly property var communityAppTemplates: {
        const out = [];
        for (let i = 0; i < appTemplates.length; i++) {
            if (appTemplates[i] && !appTemplates[i].builtin)
                out.push(appTemplates[i]);
        }
        return out;
    }
    readonly property var importedAppTemplates: {
        const out = [];
        for (let i = 0; i < appTemplates.length; i++) {
            const item = appTemplates[i];
            if (item && String(item.originKind || "") === "imported")
                out.push(item);
        }
        return out;
    }
    readonly property var filteredInstalledTemplates: {
        const filter = String(appTemplateSourceFilter || "all");
        const out = [];
        for (let i = 0; i < appTemplates.length; i++) {
            const item = appTemplates[i];
            if (!item)
                continue;
            if (filter === "builtin" && !item.builtin)
                continue;
            if (filter === "community" && item.builtin)
                continue;
            out.push(item);
        }
        return out;
    }
    readonly property var selectedConfigTemplate: {
        const sid = String(selectedConfigTemplateId || "");
        if (sid === "")
            return null;
        for (let i = 0; i < appTemplates.length; i++) {
            const item = appTemplates[i];
            if (item && String(item.id || "") === sid)
                return item;
        }
        return null;
    }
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
    readonly property var surfaceTintOptions: [
        { text: "Off", value: 0.0 },
        { text: "Subtle", value: 1.0 },
        { text: "Rich", value: 1.5 }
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

    function snappedSurfaceTint(value) {
        let best = 1.0;
        let bestDiff = 999;
        for (let i = 0; i < surfaceTintOptions.length; i++) {
            const diff = Math.abs(Number(value) - surfaceTintOptions[i].value);
            if (diff < bestDiff) {
                bestDiff = diff;
                best = surfaceTintOptions[i].value;
            }
        }
        return best;
    }

    function surfaceTintName(value) {
        const snapped = snappedSurfaceTint(value);
        for (let i = 0; i < surfaceTintOptions.length; i++) {
            if (surfaceTintOptions[i].value === snapped)
                return surfaceTintOptions[i].text;
        }
        return "Subtle";
    }

    Timer {
        id: schemeReapplyTimer

        interval: 450
        repeat: false
        onTriggered: Theme.reapplyExternalThemes()
    }


    readonly property bool riceProfileActionRunning: riceProfileActionProcess.running
    readonly property bool appTemplateListRunning: appTemplateListProcess.running
    readonly property bool appTemplateActionRunning: appTemplateActionProcess.running
    readonly property bool presetActionRunning: presetActionProcess.running

    function scheduleSchemeReapply() {
        schemeReapplyTimer.restart();
    }

    property bool _presetsLoaded: false
    property bool _riceLoaded: false
    property bool _templatesLoaded: false
    property bool _tokensLoaded: false

    function ensureTabDataLoaded(tabId) {
        if (tabId === "rice") {
            if (!root._riceLoaded) {
                root._riceLoaded = true;
                root.reloadRiceProfiles();
            }
        } else if (tabId === "templates") {
            if (!root._templatesLoaded) {
                root._templatesLoaded = true;
                root.reloadAppTemplates();
            }
            if (!root._tokensLoaded) {
                root._tokensLoaded = true;
                paletteTokensProcess.running = true;
            }
        } else if (tabId === "editor") {
            if (!root._presetsLoaded) {
                root._presetsLoaded = true;
                root.reloadPresets();
            }
        }
    }

    onActiveSubTabChanged: root.ensureTabDataLoaded(activeSubTab)

    function openColorDialog(dialogIndex) {
        colorDialogLoader.dialogIndex = dialogIndex;
        colorDialogLoader.active = false;
        colorDialogLoader.active = true;
    }

    function openImportDialog() {
        importPaletteDialogLoader.active = false;
        importPaletteDialogLoader.active = true;
    }

    function openExportDialog() {
        exportPaletteDialogLoader.active = false;
        exportPaletteDialogLoader.active = true;
    }

    function confirmDeletePreset(id, name) {
        deleteConfirmDialogLoader.presetId = id;
        deleteConfirmDialogLoader.presetName = name;
        deleteConfirmDialogLoader.active = false;
        deleteConfirmDialogLoader.active = true;
    }

    function confirmDeleteRiceProfile(id, name) {
        deleteRiceProfileDialogLoader.profileId = id;
        deleteRiceProfileDialogLoader.profileName = name;
        deleteRiceProfileDialogLoader.active = false;
        deleteRiceProfileDialogLoader.active = true;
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

    function setAppTemplateScriptHooks(tpl, allowed) {
        if (!tpl || !tpl.id)
            return;
        const tid = String(tpl.id);
        const flag = Boolean(allowed);
        runAppTemplateAction(
            ["set-script-hooks", tid, flag ? "true" : "false"],
            (flag ? "Allowing" : "Disabling") + " hook scripts for " + (tpl.name || tid) + "…"
        );
        const next = [];
        for (let i = 0; i < root.templateCatalogItems.length; i++) {
            const item = root.templateCatalogItems[i];
            if (!item || item.id !== tid) {
                next.push(item);
                continue;
            }
            const copy = Object.assign({}, item);
            copy.scriptHooksAllowed = flag;
            next.push(copy);
        }
        root.templateCatalogItems = next;
    }

    function openImportTemplateFileDialog() {
        importTemplateFileDialogLoader.active = false;
        importTemplateFileDialogLoader.active = true;
    }

    function openImportTemplateFolderDialog() {
        importTemplateFolderDialogLoader.active = false;
        importTemplateFolderDialogLoader.active = true;
    }

    function runImportTemplateAction(argsList, mode, pendingText) {
        if (importTemplateActionProcess.running) {
            root.importTemplateStatus = "A template operation is already running. Please wait.";
            return;
        }
        root.importTemplateActionMode = mode;
        root._impStdoutText = "";
        root._impStderrText = "";
        root.importTemplateStatus = pendingText || "Updating imported template…";
        importTemplateActionProcess.command = [
            "python3",
            Quickshell.shellDir + "/Scripts/theme/template_engine.py"
        ].concat(argsList);
        importTemplateActionProcess.running = true;
    }

    function importManualTemplate() {
        const src = String(root.importTemplateSource || "").trim();
        if (src === "") {
            root.importTemplateStatus = "Enter a GitHub URL or choose a local file/folder first.";
            return;
        }
        const argsList = ["import", "--source", src];
        const name = String(root.importTemplateName || "").trim();
        const outPath = String(root.importTemplateOutput || "").trim();
        if (name !== "")
            argsList.push("--name", name);
        if (outPath !== "")
            argsList.push("--output-path", outPath);
        const pending = src.startsWith("http")
            ? "Downloading template from GitHub…"
            : "Importing template from your device…";
        runImportTemplateAction(argsList, "import", pending);
    }

    function previewImportedTemplate(templateId) {
        if (!templateId)
            return;
        runImportTemplateAction(["preview", String(templateId)], "preview", "Preparing preview…");
    }

    function restoreImportedTemplate(templateId) {
        if (!templateId)
            return;
        runImportTemplateAction(["restore", String(templateId)], "restore", "Restoring backups…");
    }

    function removeImportedTemplate(templateId) {
        if (!templateId)
            return;
        if (root.selectedConfigTemplateId === String(templateId))
            root.selectedConfigTemplateId = "";
        runImportTemplateAction(["remove", String(templateId)], "remove", "Removing template…");
    }

    function toggleImportedTemplate(templateId, checked) {
        if (!templateId)
            return;
        if (checked)
            runImportTemplateAction(["set-enabled", String(templateId), "true"], "set-enabled", "Enabling template…");
        else
            runImportTemplateAction(["restore", String(templateId)], "restore", "Disabling template…");
    }

    function fetchTemplateCatalog() {
        if (root.templateCatalogLoading || root.templateCatalogBusyId !== "" || templateCatalogFetchProc.running || templateCatalogActionProc.running)
            return;
        root._tcatFetchExited = false;
        root._tcatFetchExitCode = -1;
        root._tcatFetchStdoutDone = false;
        root._tcatFetchStdoutText = "";
        root._tcatFetchStderrText = "";
        root._tcatFetchDone = false;
        root.templateCatalogLoading = true;
        root.templateCatalogError = "";
        root.templateCatalogNote = "";
        templateCatalogFetchGraceTimer.stop();
        templateCatalogFetchTimeoutTimer.restart();
        templateCatalogFetchProc.running = true;
    }

    function _tryFinishTemplateCatalogFetch() {
        if (root._tcatFetchExited && root._tcatFetchStdoutDone) {
            root._finishTemplateCatalogFetch();
            return true;
        }
        return false;
    }

    function _finishTemplateCatalogFetch() {
        if (root._tcatFetchDone)
            return;
        root._tcatFetchDone = true;
        templateCatalogFetchGraceTimer.stop();
        templateCatalogFetchTimeoutTimer.stop();
        const outText = String(root._tcatFetchStdoutText || templateCatalogFetchOut.text || "").trim();
        const errText = String(root._tcatFetchStderrText || templateCatalogFetchErr.text || "").trim();
        try {
            if (outText === "")
                throw new Error(errText || ("Empty response from template_catalog.py (exit " + root._tcatFetchExitCode + ")"));
            const parsed = JSON.parse(outText);
            if (root._tcatFetchExitCode === 0 && parsed && parsed.ok === true && Array.isArray(parsed.templates)) {
                root.templateCatalogItems = parsed.templates;
                root.templateCatalogLoaded = true;
                root.templateCatalogCached = Boolean(parsed.cached);
                root.templateCatalogNote = parsed.warning ? String(parsed.warning) : "";
                root.templateCatalogError = "";
            } else {
                const msg = (parsed && parsed.error ? String(parsed.error).trim() : "")
                    || errText
                    || ("template_catalog.py exited with " + root._tcatFetchExitCode);
                root.templateCatalogError = msg;
                console.warn("Veyra template catalog fetch failed:", msg);
            }
        } catch (err) {
            const msg = errText || ("Could not parse catalog response: " + err);
            root.templateCatalogError = msg;
            console.warn("Veyra template catalog fetch error:", msg);
        }
        root.templateCatalogLoading = false;
    }

    function runTemplateCatalogAction(action, templateId) {
        if (root.templateCatalogLoading || root.templateCatalogBusyId !== "" || templateCatalogActionProc.running || templateCatalogFetchProc.running)
            return;
        const tid = String(templateId || "");
        if (tid === "")
            return;
        const subcmd = action === "uninstall" ? "uninstall" : (action === "update" ? "update" : "install");
        root._tcatActExited = false;
        root._tcatActExitCode = -1;
        root._tcatActStdoutDone = false;
        root._tcatActStdoutText = "";
        root._tcatActStderrText = "";
        root._tcatActDone = false;
        root.templateCatalogBusyId = tid;
        root.templateCatalogBusyAction = subcmd;
        root.templateCatalogError = "";
        root.templateCatalogNote = "";
        templateCatalogActionGraceTimer.stop();
        templateCatalogActionTimeoutTimer.restart();
        if (subcmd === "uninstall") {
            templateCatalogActionProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/theme/template_catalog.py",
                "--data-dir",
                XdgPaths.dataDir,
                "uninstall",
                tid
            ];
        } else {
            templateCatalogActionProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/theme/template_catalog.py",
                "--data-dir",
                XdgPaths.dataDir,
                "--timeout",
                "10",
                subcmd,
                tid
            ];
        }
        templateCatalogActionProc.running = true;
    }

    function _tryFinishTemplateCatalogAction() {
        if (root._tcatActExited && root._tcatActStdoutDone) {
            root._finishTemplateCatalogAction();
            return true;
        }
        return false;
    }

    function _finishTemplateCatalogAction() {
        if (root._tcatActDone)
            return;
        root._tcatActDone = true;
        templateCatalogActionGraceTimer.stop();
        templateCatalogActionTimeoutTimer.stop();
        const tid = root.templateCatalogBusyId;
        const act = root.templateCatalogBusyAction;
        const outText = String(root._tcatActStdoutText || templateCatalogActionOut.text || "").trim();
        const errText = String(root._tcatActStderrText || templateCatalogActionErr.text || "").trim();
        try {
            if (outText === "")
                throw new Error(errText || ("Empty response from template_catalog.py (exit " + root._tcatActExitCode + ")"));
            const parsed = JSON.parse(outText);
            if (root._tcatActExitCode === 0 && parsed && parsed.ok === true) {
                root.applyLocalTemplateCatalogStatus(tid, act);
                root.reloadAppTemplates();
                if (act === "uninstall")
                    root.templateCatalogNote = "Uninstalled " + tid + ".";
                else if (act === "update")
                    root.templateCatalogNote = "Updated " + tid + ".";
                else
                    root.templateCatalogNote = "Installed " + tid + ".";
                root.templateCatalogError = "";
            } else {
                const msg = (parsed && parsed.error ? String(parsed.error).trim() : "")
                    || errText
                    || ("template_catalog.py exited with " + root._tcatActExitCode);
                root.templateCatalogError = msg;
                console.warn("Veyra template catalog action failed:", act, tid, msg);
            }
        } catch (err) {
            const msg = errText || ("Could not parse catalog action output: " + err);
            root.templateCatalogError = msg;
            console.warn("Veyra template catalog action error:", act, tid, msg);
        }
        root.templateCatalogBusyId = "";
        root.templateCatalogBusyAction = "";
    }

    function applyLocalTemplateCatalogStatus(templateId, action) {
        const next = [];
        for (let i = 0; i < root.templateCatalogItems.length; i++) {
            const item = root.templateCatalogItems[i];
            if (!item || item.id !== templateId) {
                next.push(item);
                continue;
            }
            const copy = Object.assign({}, item);
            if (action === "uninstall") {
                copy.installed = false;
                copy.updateAvailable = false;
                copy.status = "available";
                copy.installedVersion = "";
                copy.scriptHooksAllowed = false;
            } else {
                copy.installed = true;
                copy.updateAvailable = false;
                copy.status = "installed";
                copy.installedVersion = String(item.version || "");
            }
            next.push(copy);
        }
        root.templateCatalogItems = next;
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
            darkSurfaceTint: root.snappedSurfaceTint(SettingsService.darkSurfaceTint),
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
        const prevSurfaceTint = SettingsService.darkSurfaceTint;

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
        if (s.darkSurfaceTint !== undefined)
            SettingsService.darkSurfaceTint = Number(s.darkSurfaceTint);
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
        if (SettingsService.matugenSchemeType !== prevScheme || SettingsService.matugenContrast !== prevContrast || SettingsService.darkSurfaceTint !== prevSurfaceTint)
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
        if (activeSubTab !== "palette")
            ensureTabDataLoaded(activeSubTab);
    }

    Connections {
        target: Theme
        function onThemeApplied() {
            if (!colorDialogLoader.active)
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

    Timer {
        id: templateCatalogFetchGraceTimer

        interval: 80
        repeat: false
        onTriggered: root._finishTemplateCatalogFetch()
    }

    Timer {
        id: templateCatalogFetchTimeoutTimer

        interval: 15000
        repeat: false
        running: root.templateCatalogLoading
        onTriggered: {
            if (root._tcatFetchDone)
                return;
            root._tcatFetchDone = true;
            templateCatalogFetchGraceTimer.stop();
            templateCatalogFetchProc.running = false;
            root.templateCatalogLoading = false;
            root.templateCatalogError = "Catalog request timed out — check your connection and click Refresh.";
            console.warn("Veyra template catalog fetch timed out");
        }
    }

    Timer {
        id: templateCatalogActionGraceTimer

        interval: 80
        repeat: false
        onTriggered: root._finishTemplateCatalogAction()
    }

    Timer {
        id: templateCatalogActionTimeoutTimer

        interval: 30000
        repeat: false
        running: root.templateCatalogBusyId !== ""
        onTriggered: {
            if (root._tcatActDone)
                return;
            root._tcatActDone = true;
            templateCatalogActionGraceTimer.stop();
            templateCatalogActionProc.running = false;
            root.templateCatalogBusyId = "";
            root.templateCatalogBusyAction = "";
            root.templateCatalogError = "Catalog operation timed out — check your connection and try again.";
            console.warn("Veyra template catalog action timed out");
        }
    }

    Process {
        id: templateCatalogFetchProc

        command: [
            "python3",
            Quickshell.shellDir + "/Scripts/theme/template_catalog.py",
            "--data-dir",
            XdgPaths.dataDir,
            "--timeout",
            "8",
            "list"
        ]
        stdout: StdioCollector {
            id: templateCatalogFetchOut

            onStreamFinished: {
                root._tcatFetchStdoutText = text;
                root._tcatFetchStdoutDone = true;
                root._tryFinishTemplateCatalogFetch();
            }
        }
        stderr: StdioCollector {
            id: templateCatalogFetchErr

            onStreamFinished: {
                root._tcatFetchStderrText = text;
            }
        }
        onExited: function(exitCode) {
            root._tcatFetchExited = true;
            root._tcatFetchExitCode = exitCode;
            if (!root._tryFinishTemplateCatalogFetch())
                templateCatalogFetchGraceTimer.restart();
        }
        onRunningChanged: {
            if (!running && root.templateCatalogLoading && !root._tcatFetchExited)
                templateCatalogFetchGraceTimer.restart();
        }
    }

    Process {
        id: templateCatalogActionProc

        command: []
        stdout: StdioCollector {
            id: templateCatalogActionOut

            onStreamFinished: {
                root._tcatActStdoutText = text;
                root._tcatActStdoutDone = true;
                root._tryFinishTemplateCatalogAction();
            }
        }
        stderr: StdioCollector {
            id: templateCatalogActionErr

            onStreamFinished: {
                root._tcatActStderrText = text;
            }
        }
        onExited: function(exitCode) {
            root._tcatActExited = true;
            root._tcatActExitCode = exitCode;
            if (!root._tryFinishTemplateCatalogAction())
                templateCatalogActionGraceTimer.restart();
        }
        onRunningChanged: {
            if (!running && root.templateCatalogBusyId !== "" && !root._tcatActExited)
                templateCatalogActionGraceTimer.restart();
        }
    }

    Process {
        id: importTemplateActionProcess

        command: []
        stdout: StdioCollector {
            id: importTemplateActionOut

            onStreamFinished: root._impStdoutText = text
        }
        stderr: StdioCollector {
            id: importTemplateActionErr

            onStreamFinished: root._impStderrText = text
        }
        onExited: function(exitCode) {
            const mode = root.importTemplateActionMode;
            const outText = String(root._impStdoutText || importTemplateActionOut.text || "").trim();
            const errText = String(root._impStderrText || importTemplateActionErr.text || "").trim();
            if (exitCode === 0 && mode === "preview") {
                root.importTemplatePreviewText = outText || "The engine returned an empty preview.";
                root.importTemplateStatus = "Preview ready. No app files have been written.";
                importTemplatePreviewDialogLoader.active = false;
                importTemplatePreviewDialogLoader.active = true;
            } else if (exitCode === 0) {
                root.importTemplateStatus = outText || "Template operation completed.";
                if (mode === "import") {
                    root.importTemplateSource = "";
                    root.importTemplateName = "";
                    root.importTemplateOutput = "";
                }
            } else {
                root.importTemplateStatus = errText || outText || "Template operation failed.";
            }
            root.reloadAppTemplates();
        }
    }

    Loader {
        id: importTemplateFileDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            FileDialog {
                title: "Select a custom theme template file"
                fileMode: FileDialog.OpenFile
                nameFilters: ["Template files (*.toml *.css *.conf *.ini *.json *.yaml *.yml *.txt)", "All files (*)"]
                onAccepted: {
                    root.importTemplateSource = selectedFile.toString();
                    Qt.callLater(() => { importTemplateFileDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { importTemplateFileDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
    }

    Loader {
        id: importTemplateFolderDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            FolderDialog {
                title: "Select a Noctalia template folder"
                onAccepted: {
                    root.importTemplateSource = selectedFolder.toString();
                    Qt.callLater(() => { importTemplateFolderDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { importTemplateFolderDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
    }

    Loader {
        id: importTemplatePreviewDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            Dialog {
                title: "Generated template preview"
                modal: true
                anchors.centerIn: Overlay.overlay
                width: Math.min(720, Math.max(320, root.width - 48))
                height: Math.min(560, Math.max(300, root.height - 48))
                standardButtons: Dialog.Close
                onClosed: Qt.callLater(() => { importTemplatePreviewDialogLoader.active = false; })
                Component.onCompleted: open()

                background: Rectangle {
                    color: Tokens.surface0
                    radius: Tokens.radiusLg
                    border.width: Tokens.outlineWidth
                    border.color: Tokens.outlineSubtle
                }

                contentItem: ScrollView {
                    id: importTemplatePreviewScroll

                    clip: true
                    contentWidth: availableWidth
                    ScrollBar.vertical.policy: ScrollBar.AsNeeded

                    Text {
                        width: importTemplatePreviewScroll.availableWidth
                        text: root.importTemplatePreviewText
                        color: Tokens.textPrimary
                        wrapMode: Text.WrapAnywhere
                        textFormat: Text.PlainText
                        font.family: "monospace"
                        font.pixelSize: 11
                    }
                }
            }
        }
    }

    Loader {
        id: colorDialogLoader

        property int dialogIndex: 0

        visible: false
        active: false
        sourceComponent: Component {
            ColorDialog {
                title: {
                    if (colorDialogLoader.dialogIndex === 0) return "Background color";
                    if (colorDialogLoader.dialogIndex === 1) return "Foreground color";
                    if (colorDialogLoader.dialogIndex === 2) return "Accent color";
                    return "Complementary accent";
                }
                selectedColor: {
                    if (colorDialogLoader.dialogIndex === 0) return root.draftBg;
                    if (colorDialogLoader.dialogIndex === 1) return root.draftFg;
                    if (colorDialogLoader.dialogIndex === 2) return root.draftAccent;
                    return root.draftComplementary;
                }
                onAccepted: {
                    if (colorDialogLoader.dialogIndex === 0) root.draftBg = selectedColor;
                    else if (colorDialogLoader.dialogIndex === 1) root.draftFg = selectedColor;
                    else if (colorDialogLoader.dialogIndex === 2) root.draftAccent = selectedColor;
                    else root.draftComplementary = selectedColor;
                    Qt.callLater(() => { colorDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { colorDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
    }

    Loader {
        id: importPaletteDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            FileDialog {
                title: "Import Veyra palette"
                fileMode: FileDialog.OpenFile
                nameFilters: ["Veyra palette (*.json)", "JSON files (*.json)"]
                onAccepted: {
                    root.presetActionMode = "import";
                    presetActionProcess.command = ["python3", Quickshell.shellDir + "/Scripts/theme/theme_preset_manager.py", "import", selectedFile.toLocalFile()];
                    presetActionProcess.running = true;
                    Qt.callLater(() => { importPaletteDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { importPaletteDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
    }

    Loader {
        id: exportPaletteDialogLoader

        visible: false
        active: false
        sourceComponent: Component {
            FileDialog {
                title: "Export Veyra palette"
                fileMode: FileDialog.SaveFile
                defaultSuffix: "json"
                nameFilters: ["Veyra palette (*.json)", "JSON files (*.json)"]
                onAccepted: {
                    root.exportCurrentPalette(selectedFile.toLocalFile());
                    Qt.callLater(() => { exportPaletteDialogLoader.active = false; });
                }
                onRejected: Qt.callLater(() => { exportPaletteDialogLoader.active = false; })
                Component.onCompleted: open()
            }
        }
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

    Loader {
        id: subTabLoader

        Layout.fillWidth: true
        Layout.fillHeight: false
        asynchronous: true
        sourceComponent: {
            if (root.activeSubTab === "rice")
                return riceTabComp;
            if (root.activeSubTab === "templates")
                return templatesTabComp;
            if (root.activeSubTab === "editor")
                return editorTabComp;
            return paletteTabComp;
        }
    }

    Component {
        id: paletteTabComp

        ThemePaletteTab {
            studio: root
        }
    }

    Component {
        id: riceTabComp

        ThemeRiceProfilesTab {
            studio: root
        }
    }

    Component {
        id: templatesTabComp

        ThemeAppTemplatesTab {
            studio: root
        }
    }

    Component {
        id: editorTabComp

        ThemeEditorPresetsTab {
            studio: root
        }
    }

    Loader {
        id: deleteConfirmDialogLoader

        property string presetId: ""
        property string presetName: ""

        visible: false
        active: false
        sourceComponent: Component {
            Dialog {
                anchors.centerIn: Overlay.overlay
                width: 380
                title: "Delete palette?"
                modal: true
                standardButtons: Dialog.Yes | Dialog.No
                onAccepted: root.deletePreset(deleteConfirmDialogLoader.presetId)
                onClosed: Qt.callLater(() => { deleteConfirmDialogLoader.active = false; })
                Component.onCompleted: open()
                contentItem: Item {
                    implicitWidth: 340
                    implicitHeight: deleteConfirmText.implicitHeight + 16

                    ThemedText {
                        id: deleteConfirmText

                        anchors.fill: parent
                        anchors.margins: 8
                        text: "Delete '" + deleteConfirmDialogLoader.presetName + "'? This cannot be undone."
                        color: Tokens.textPrimary
                        customSize: 12
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }

    Loader {
        id: deleteRiceProfileDialogLoader

        property string profileId: ""
        property string profileName: ""

        visible: false
        active: false
        sourceComponent: Component {
            Dialog {
                anchors.centerIn: Overlay.overlay
                width: 380
                title: "Delete rice profile?"
                modal: true
                standardButtons: Dialog.Yes | Dialog.No
                onAccepted: root.deleteRiceProfile(deleteRiceProfileDialogLoader.profileId)
                onClosed: Qt.callLater(() => { deleteRiceProfileDialogLoader.active = false; })
                Component.onCompleted: open()
                contentItem: Item {
                    implicitWidth: 340
                    implicitHeight: deleteRiceProfileText.implicitHeight + 16

                    ThemedText {
                        id: deleteRiceProfileText

                        anchors.fill: parent
                        anchors.margins: 8
                        text: "Delete '" + deleteRiceProfileDialogLoader.profileName + "'? This cannot be undone."
                        color: Tokens.textPrimary
                        customSize: 12
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
