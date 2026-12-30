import QtQuick
import Quickshell
import Quickshell.Io
import qs.Core
import qs.Core.Services

// Hyprland compositor visual effects, shaders, window opacity, and keyboard layout domain.
Item {
    id: cfg

    property bool loaded: false

    signal dirty()

    property bool shadowGlowEnabled: true
    property string shadowGlowMode: "accent"
    property int shadowGlowOpacity: 80
    property string hyprAnimCurve: "overshot"
    property string hyprAnimWindowStyle: "popin 80%"
    property string hyprAnimWorkspaceStyle: "slide"
    property string hyprAnimSpecialStyle: "slidevert"
    property string hyprAnimLayerStyle: "popin 90%"
    property bool hyprAnimBorderSpin: true
    property int hyprAnimBorderSpeed: 60
    property bool hyprAnimLayers: true
    property bool hyprAnimWorkspaceWraparound: false
    property bool hyprAnimManualResizes: false
    property bool hyprAnimMouseDragging: false
    property string hyprBlurVariant: "kawase"
    property string hyprScreenShader: "none"
    property string hyprBorderStyle: "gradient"
    property int hyprBorderAngle: 45
    property bool hyprSmartGaps: false
    property bool hyprSmartBorderless: false
    property int appOpacityBrowsers: 100
    property int appOpacityDiscord: 93
    property int appOpacitySpotify: 93
    property int appOpacityTelegram: 93
    property int appOpacityDolphin: 93
    property int appOpacityEditors: 95
    property int appOpacityMedia: 100
    property int terminalOpacityFoot: 90
    property int terminalOpacityKitty: 90
    property var enabledKbLayouts: ["us"]
    property string kbToggleShortcut: "grp:alt_shift_toggle"
    property string kbCapsBehavior: ""
    property int kbRepeatRate: 40
    property int kbRepeatDelay: 400
    property bool kbNumlockByDefault: true
    property bool gestureWorkspaceEnabled: true
    property bool gestureWorkspaceInvert: true

    readonly property string keyboardOptionsCombined: {
        const parts = [];
        if (kbToggleShortcut && kbToggleShortcut !== "")
            parts.push(kbToggleShortcut);
        if (kbCapsBehavior && kbCapsBehavior !== "")
            parts.push(kbCapsBehavior);
        return parts.join(",");
    }

    // Keyboard layouts are stored as xkb codes. Hyprland only knows the layouts
    // it was configured with, so the list has to be applied live and also
    // persisted into hypr/veyra-settings.lua for the next login.
    readonly property string keyboardLayoutCodes: {
        let layouts = cfg.enabledKbLayouts || [];
        let codes = [];
        for (let i = 0; i < layouts.length; i++) {
            let code = String(layouts[i] || "").trim();
            if (/^[A-Za-z0-9_-]{1,20}$/.test(code) && codes.indexOf(code) === -1)
                codes.push(code);
        }
        return codes.length > 0 ? codes.join(",") : "us";
    }

    function applyKeyboardLayouts() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        kbLayoutApplyProc.command = [
            "hyprctl",
            "eval",
            "hl.config({input = {kb_layout = '" + keyboardLayoutCodes
                + "', kb_options = '" + keyboardOptionsCombined
                + "', repeat_rate = " + Math.max(10, Math.min(120, Math.round(kbRepeatRate)))
                + ", repeat_delay = " + Math.max(100, Math.min(1500, Math.round(kbRepeatDelay)))
                + ", numlock_by_default = " + (kbNumlockByDefault ? "true" : "false")
                + "}})"
        ];
        kbLayoutApplyProc.running = false;
        kbLayoutApplyProc.running = true;
        kbLayoutPersistProc.command = ["python3", Quickshell.shellDir + "/Core/Services/scripts/update_veyra_prefs.py", JSON.stringify({
            "keyboard_layout": keyboardLayoutCodes,
            "keyboard_options": keyboardOptionsCombined,
            "repeat_rate": Math.max(10, Math.min(120, Math.round(kbRepeatRate))),
            "repeat_delay": Math.max(100, Math.min(1500, Math.round(kbRepeatDelay))),
            "numlock_by_default": kbNumlockByDefault
        })];
        kbLayoutPersistProc.running = false;
        kbLayoutPersistProc.running = true;
    }

    function applyAnimationPreset(preset) {
        if (preset === "expressive") {
            hyprAnimCurve = "overshot";
            hyprAnimWindowStyle = "popin 80%";
            hyprAnimWorkspaceStyle = "slide";
            hyprAnimSpecialStyle = "slidevert";
            hyprAnimLayerStyle = "popin 90%";
            hyprAnimBorderSpin = true;
            hyprAnimLayers = true;
            hyprAnimManualResizes = false;
            hyprAnimMouseDragging = false;
            HyprlandService.enableAnimations = true;
            HyprlandService.animationSpeedFactor = 1.0;
        } else if (preset === "snappy") {
            hyprAnimCurve = "snappy";
            hyprAnimWindowStyle = "popin 90%";
            hyprAnimWorkspaceStyle = "slidefade 20%";
            hyprAnimSpecialStyle = "fade";
            hyprAnimLayerStyle = "fade";
            hyprAnimBorderSpin = false;
            hyprAnimLayers = true;
            hyprAnimManualResizes = false;
            hyprAnimMouseDragging = false;
            HyprlandService.enableAnimations = true;
            HyprlandService.animationSpeedFactor = 1.5;
        } else if (preset === "silk") {
            hyprAnimCurve = "silk";
            hyprAnimWindowStyle = "slide";
            hyprAnimWorkspaceStyle = "slidefade 20%";
            hyprAnimSpecialStyle = "slidefadevert 20%";
            hyprAnimLayerStyle = "slide top";
            hyprAnimBorderSpin = true;
            hyprAnimLayers = true;
            hyprAnimManualResizes = true;
            hyprAnimMouseDragging = true;
            HyprlandService.enableAnimations = true;
            HyprlandService.animationSpeedFactor = 0.9;
        } else if (preset === "bouncy") {
            hyprAnimCurve = "bouncy";
            hyprAnimWindowStyle = "popin 60%";
            hyprAnimWorkspaceStyle = "slidevert";
            hyprAnimSpecialStyle = "popin 85%";
            hyprAnimLayerStyle = "popin 90%";
            hyprAnimBorderSpin = true;
            hyprAnimLayers = true;
            hyprAnimManualResizes = true;
            hyprAnimMouseDragging = false;
            HyprlandService.enableAnimations = true;
            HyprlandService.animationSpeedFactor = 1.0;
        } else if (preset === "minimal") {
            hyprAnimCurve = "instant";
            hyprAnimWindowStyle = "popin 90%";
            hyprAnimWorkspaceStyle = "fade";
            hyprAnimSpecialStyle = "fade";
            hyprAnimLayerStyle = "fade";
            hyprAnimBorderSpin = false;
            hyprAnimLayers = false;
            hyprAnimManualResizes = false;
            hyprAnimMouseDragging = false;
            HyprlandService.enableAnimations = true;
            HyprlandService.animationSpeedFactor = 2.0;
        }
    }

    function applyShadowGlow() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        shadowGlowSyncTimer.restart();
    }

    function _applyShadowGlowNow() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        shadowGlowPersistProc.command = [
            "python3",
            Quickshell.shellDir + "/Core/Services/scripts/update_veyra_prefs.py",
            JSON.stringify({
                "shadow_glow_enabled": shadowGlowEnabled,
                "shadow_glow_mode": shadowGlowMode,
                "shadow_glow_opacity": Math.max(5, Math.min(100, Math.round(shadowGlowOpacity)))
            })
        ];
        shadowGlowPersistProc.running = false;
        shadowGlowPersistProc.running = true;
    }

    function applyHyprAnimations() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        hyprAnimSyncTimer.restart();
    }

    function _applyHyprAnimationsNow() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        hyprAnimPersistProc.command = [
            "python3",
            Quickshell.shellDir + "/Core/Services/scripts/update_veyra_prefs.py",
            JSON.stringify({
                "anim_curve": hyprAnimCurve,
                "anim_window_style": hyprAnimWindowStyle,
                "anim_workspace_style": hyprAnimWorkspaceStyle,
                "anim_special_style": hyprAnimSpecialStyle,
                "anim_layer_style": hyprAnimLayerStyle,
                "anim_speed_factor": Math.max(0.2, Math.min(3.0, Number(HyprlandService.animationSpeedFactor.toFixed(2)))),
                "anim_border_spin": hyprAnimBorderSpin,
                "anim_border_speed": Math.max(15, Math.min(120, Math.round(hyprAnimBorderSpeed))),
                "anim_layers": hyprAnimLayers,
                "anim_workspace_wraparound": hyprAnimWorkspaceWraparound,
                "anim_manual_resizes": hyprAnimManualResizes,
                "anim_mouse_dragging": hyprAnimMouseDragging
            })
        ];
        hyprAnimPersistProc.running = false;
        hyprAnimPersistProc.running = true;
    }

    function scheduleTerminalOpacitySync() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        terminalOpacitySyncTimer.restart();
    }

    function scheduleHyprRiceSync() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        hyprRiceSyncTimer.restart();
    }

    function applyScreenShader() {
        if (!loaded || XdgPaths.safeTestMode)
            return;
        screenShaderPersistProc.command = [
            "python3",
            Quickshell.shellDir + "/Core/Services/scripts/update_veyra_prefs.py",
            JSON.stringify({ "screen_shader": hyprScreenShader })
        ];
        screenShaderPersistProc.running = false;
        screenShaderPersistProc.running = true;
    }

    function cycleScreenShader() {
        const order = ["none", "vibrance", "bloom", "film-grain", "crt", "warm"];
        const labels = {
            "none": "Off",
            "vibrance": "Vibrance",
            "bloom": "Soft Bloom",
            "film-grain": "Film Grain",
            "crt": "CRT",
            "warm": "Warm"
        };
        const idx = order.indexOf(hyprScreenShader);
        const next = order[(idx + 1) % order.length];
        hyprScreenShader = next;
        IslandEventService.showEvent("shader", "Screen Shader", labels[next], "sparkles", -1, 1450);
    }

    function writeToPrefs(data) {
        data.enabledKbLayouts = cfg.enabledKbLayouts;
        data.kbToggleShortcut = cfg.kbToggleShortcut;
        data.kbCapsBehavior = cfg.kbCapsBehavior;
        data.kbRepeatRate = cfg.kbRepeatRate;
        data.kbRepeatDelay = cfg.kbRepeatDelay;
        data.kbNumlockByDefault = cfg.kbNumlockByDefault;
        data.gestureWorkspaceEnabled = cfg.gestureWorkspaceEnabled;
        data.gestureWorkspaceInvert = cfg.gestureWorkspaceInvert;
        data.shadowGlowEnabled = cfg.shadowGlowEnabled;
        data.shadowGlowMode = cfg.shadowGlowMode;
        data.shadowGlowOpacity = cfg.shadowGlowOpacity;
        data.hyprAnimCurve = cfg.hyprAnimCurve;
        data.hyprAnimWindowStyle = cfg.hyprAnimWindowStyle;
        data.hyprAnimWorkspaceStyle = cfg.hyprAnimWorkspaceStyle;
        data.hyprAnimSpecialStyle = cfg.hyprAnimSpecialStyle;
        data.hyprAnimLayerStyle = cfg.hyprAnimLayerStyle;
        data.hyprAnimBorderSpin = cfg.hyprAnimBorderSpin;
        data.hyprAnimBorderSpeed = cfg.hyprAnimBorderSpeed;
        data.hyprAnimLayers = cfg.hyprAnimLayers;
        data.hyprAnimWorkspaceWraparound = cfg.hyprAnimWorkspaceWraparound;
        data.hyprAnimManualResizes = cfg.hyprAnimManualResizes;
        data.hyprAnimMouseDragging = cfg.hyprAnimMouseDragging;
        data.hyprBlurVariant = cfg.hyprBlurVariant;
        data.hyprScreenShader = cfg.hyprScreenShader;
        data.hyprBorderStyle = cfg.hyprBorderStyle;
        data.hyprBorderAngle = cfg.hyprBorderAngle;
        data.hyprSmartGaps = cfg.hyprSmartGaps;
        data.hyprSmartBorderless = cfg.hyprSmartBorderless;
        data.appOpacityBrowsers = cfg.appOpacityBrowsers;
        data.appOpacityDiscord = cfg.appOpacityDiscord;
        data.appOpacitySpotify = cfg.appOpacitySpotify;
        data.appOpacityTelegram = cfg.appOpacityTelegram;
        data.appOpacityDolphin = cfg.appOpacityDolphin;
        data.appOpacityEditors = cfg.appOpacityEditors;
        data.appOpacityMedia = cfg.appOpacityMedia;
        data.terminalOpacityFoot = cfg.terminalOpacityFoot;
        data.terminalOpacityKitty = cfg.terminalOpacityKitty;
    }

    function loadFromPrefs(prefs) {
        if (prefs.shadowGlowEnabled !== undefined)
            cfg.shadowGlowEnabled = Boolean(prefs.shadowGlowEnabled);
        if (["accent", "complementary"].indexOf(prefs.shadowGlowMode) !== -1)
            cfg.shadowGlowMode = prefs.shadowGlowMode;
        if (prefs.shadowGlowOpacity !== undefined)
            cfg.shadowGlowOpacity = Math.max(5, Math.min(100, Math.round(Number(prefs.shadowGlowOpacity))));

        if (["overshot", "spring", "ease", "snappy", "bouncy", "silk", "instant"].indexOf(prefs.hyprAnimCurve) !== -1)
            cfg.hyprAnimCurve = prefs.hyprAnimCurve;
        if (["popin 80%", "popin 60%", "popin 90%", "slide", "slide top", "slide bottom", "gnomed"].indexOf(prefs.hyprAnimWindowStyle) !== -1)
            cfg.hyprAnimWindowStyle = prefs.hyprAnimWindowStyle;
        if (["slide", "slidevert", "slidefade 20%", "slidefadevert 20%", "fade"].indexOf(prefs.hyprAnimWorkspaceStyle) !== -1)
            cfg.hyprAnimWorkspaceStyle = prefs.hyprAnimWorkspaceStyle;
        if (["slidevert", "slidefadevert 20%", "fade", "popin 85%"].indexOf(prefs.hyprAnimSpecialStyle) !== -1)
            cfg.hyprAnimSpecialStyle = prefs.hyprAnimSpecialStyle;
        if (["popin 90%", "slide top", "fade"].indexOf(prefs.hyprAnimLayerStyle) !== -1)
            cfg.hyprAnimLayerStyle = prefs.hyprAnimLayerStyle;
        if (prefs.hyprAnimBorderSpin !== undefined)
            cfg.hyprAnimBorderSpin = Boolean(prefs.hyprAnimBorderSpin);
        if (prefs.hyprAnimBorderSpeed !== undefined)
            cfg.hyprAnimBorderSpeed = Math.max(15, Math.min(120, Math.round(Number(prefs.hyprAnimBorderSpeed))));
        if (prefs.hyprAnimLayers !== undefined)
            cfg.hyprAnimLayers = Boolean(prefs.hyprAnimLayers);
        if (prefs.hyprAnimWorkspaceWraparound !== undefined)
            cfg.hyprAnimWorkspaceWraparound = Boolean(prefs.hyprAnimWorkspaceWraparound);
        if (prefs.hyprAnimManualResizes !== undefined)
            cfg.hyprAnimManualResizes = Boolean(prefs.hyprAnimManualResizes);
        if (prefs.hyprAnimMouseDragging !== undefined)
            cfg.hyprAnimMouseDragging = Boolean(prefs.hyprAnimMouseDragging);
        if (["kawase", "frost", "ripple", "drops", "water", "fluid_jar", "prism", "heat_shimmer", "acrylic", "aurora", "haze"].indexOf(prefs.hyprBlurVariant) !== -1)
            cfg.hyprBlurVariant = prefs.hyprBlurVariant;
        if (["none", "vibrance", "bloom", "film-grain", "crt", "warm"].indexOf(prefs.hyprScreenShader) !== -1)
            cfg.hyprScreenShader = prefs.hyprScreenShader;

        if (["gradient", "accent", "complementary", "subtle"].indexOf(prefs.hyprBorderStyle) !== -1)
            cfg.hyprBorderStyle = prefs.hyprBorderStyle;
        if (prefs.hyprBorderAngle !== undefined && isFinite(Number(prefs.hyprBorderAngle)))
            cfg.hyprBorderAngle = Math.max(0, Math.min(360, Math.round(Number(prefs.hyprBorderAngle))));
        if (prefs.hyprSmartGaps !== undefined)
            cfg.hyprSmartGaps = Boolean(prefs.hyprSmartGaps);
        if (prefs.hyprSmartBorderless !== undefined)
            cfg.hyprSmartBorderless = Boolean(prefs.hyprSmartBorderless);
        if (prefs.appOpacityBrowsers !== undefined && isFinite(Number(prefs.appOpacityBrowsers)))
            cfg.appOpacityBrowsers = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityBrowsers))));
        if (prefs.appOpacityDiscord !== undefined && isFinite(Number(prefs.appOpacityDiscord)))
            cfg.appOpacityDiscord = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityDiscord))));
        if (prefs.appOpacitySpotify !== undefined && isFinite(Number(prefs.appOpacitySpotify)))
            cfg.appOpacitySpotify = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacitySpotify))));
        if (prefs.appOpacityTelegram !== undefined && isFinite(Number(prefs.appOpacityTelegram)))
            cfg.appOpacityTelegram = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityTelegram))));
        if (prefs.appOpacityDolphin !== undefined && isFinite(Number(prefs.appOpacityDolphin)))
            cfg.appOpacityDolphin = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityDolphin))));
        if (prefs.appOpacityEditors !== undefined && isFinite(Number(prefs.appOpacityEditors)))
            cfg.appOpacityEditors = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityEditors))));
        if (prefs.appOpacityMedia !== undefined && isFinite(Number(prefs.appOpacityMedia)))
            cfg.appOpacityMedia = Math.max(50, Math.min(100, Math.round(Number(prefs.appOpacityMedia))));
        if (prefs.terminalOpacityFoot !== undefined && isFinite(Number(prefs.terminalOpacityFoot)))
            cfg.terminalOpacityFoot = Math.max(40, Math.min(100, Math.round(Number(prefs.terminalOpacityFoot))));
        if (prefs.terminalOpacityKitty !== undefined && isFinite(Number(prefs.terminalOpacityKitty)))
            cfg.terminalOpacityKitty = Math.max(40, Math.min(100, Math.round(Number(prefs.terminalOpacityKitty))));

        if (prefs.enabledKbLayouts !== undefined)
            cfg.enabledKbLayouts = prefs.enabledKbLayouts;
        if (typeof prefs.kbToggleShortcut === "string")
            cfg.kbToggleShortcut = prefs.kbToggleShortcut;
        if (typeof prefs.kbCapsBehavior === "string")
            cfg.kbCapsBehavior = prefs.kbCapsBehavior;
        if (prefs.kbRepeatRate !== undefined && isFinite(Number(prefs.kbRepeatRate)))
            cfg.kbRepeatRate = Math.max(10, Math.min(120, Math.round(Number(prefs.kbRepeatRate))));
        if (prefs.kbRepeatDelay !== undefined && isFinite(Number(prefs.kbRepeatDelay)))
            cfg.kbRepeatDelay = Math.max(100, Math.min(1500, Math.round(Number(prefs.kbRepeatDelay))));
        if (prefs.kbNumlockByDefault !== undefined)
            cfg.kbNumlockByDefault = Boolean(prefs.kbNumlockByDefault);
        if (prefs.gestureWorkspaceEnabled !== undefined)
            cfg.gestureWorkspaceEnabled = Boolean(prefs.gestureWorkspaceEnabled);
        if (prefs.gestureWorkspaceInvert !== undefined)
            cfg.gestureWorkspaceInvert = Boolean(prefs.gestureWorkspaceInvert);
    }

    onEnabledKbLayoutsChanged: {
        if (loaded) {
            dirty();
            applyKeyboardLayouts();
        }
    }
    onKbToggleShortcutChanged: { if (loaded) { dirty(); applyKeyboardLayouts(); } }
    onKbCapsBehaviorChanged: { if (loaded) { dirty(); applyKeyboardLayouts(); } }
    onKbRepeatRateChanged: { if (loaded) { dirty(); applyKeyboardLayouts(); } }
    onKbRepeatDelayChanged: { if (loaded) { dirty(); applyKeyboardLayouts(); } }
    onKbNumlockByDefaultChanged: { if (loaded) { dirty(); applyKeyboardLayouts(); } }
    onGestureWorkspaceEnabledChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onGestureWorkspaceInvertChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onHyprBlurVariantChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onHyprAnimSpecialStyleChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimLayerStyleChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimWorkspaceWraparoundChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimManualResizesChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimMouseDraggingChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onShadowGlowEnabledChanged: { if (loaded) { dirty(); applyShadowGlow(); } }
    onShadowGlowModeChanged: { if (loaded) { dirty(); applyShadowGlow(); } }
    onShadowGlowOpacityChanged: { if (loaded) { dirty(); applyShadowGlow(); } }
    onHyprAnimCurveChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimWindowStyleChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimWorkspaceStyleChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimBorderSpinChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimBorderSpeedChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprAnimLayersChanged: { if (loaded) { dirty(); applyHyprAnimations(); } }
    onHyprScreenShaderChanged: { if (loaded) { dirty(); applyScreenShader(); } }
    onHyprBorderStyleChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onHyprBorderAngleChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onHyprSmartGapsChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onHyprSmartBorderlessChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityBrowsersChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityDiscordChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacitySpotifyChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityTelegramChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityDolphinChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityEditorsChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onAppOpacityMediaChanged: { if (loaded) { dirty(); scheduleHyprRiceSync(); } }
    onTerminalOpacityFootChanged: { if (loaded) { dirty(); scheduleTerminalOpacitySync(); } }
    onTerminalOpacityKittyChanged: { if (loaded) { dirty(); scheduleTerminalOpacitySync(); } }

    Process { id: kbLayoutApplyProc; running: false }
    Process { id: kbLayoutPersistProc; running: false }

    Process {
        id: shadowGlowPersistProc

        running: false
        onExited: (exitCode) => {
            if (exitCode === 0) {
                shadowGlowReloadProc.running = false;
                shadowGlowReloadProc.running = true;
            }
        }
    }

    Process {
        id: shadowGlowReloadProc

        command: ["hyprctl", "reload"]
        running: false
    }

    Process {
        id: hyprAnimPersistProc

        running: false
        onExited: (exitCode) => {
            if (exitCode === 0) {
                shadowGlowReloadProc.running = false;
                shadowGlowReloadProc.running = true;
            }
        }
    }

    Timer {
        id: shadowGlowSyncTimer

        interval: 65
        repeat: false
        onTriggered: cfg._applyShadowGlowNow()
    }

    Timer {
        id: hyprAnimSyncTimer

        interval: 65
        repeat: false
        onTriggered: cfg._applyHyprAnimationsNow()
    }

    Timer {
        id: terminalOpacitySyncTimer

        interval: 75
        repeat: false
        onTriggered: {
            terminalOpacitySyncProc.command = [
                "python3",
                Quickshell.shellDir + "/Scripts/system/terminal_opacity.py",
                "sync",
                String(Math.max(40, Math.min(100, Math.round(cfg.terminalOpacityFoot)))),
                String(Math.max(40, Math.min(100, Math.round(cfg.terminalOpacityKitty))))
            ];
            terminalOpacitySyncProc.running = false;
            terminalOpacitySyncProc.running = true;
        }
    }

    Process { id: terminalOpacitySyncProc; running: false }

    Timer {
        id: hyprRiceSyncTimer

        interval: 75
        repeat: false
        onTriggered: {
            hyprRicePersistProc.command = [
                "python3",
                Quickshell.shellDir + "/Core/Services/scripts/update_veyra_prefs.py",
                JSON.stringify({
                    "border_style": hyprBorderStyle,
                    "border_angle": Math.max(0, Math.min(360, Math.round(hyprBorderAngle))),
                    "blur_variant": hyprBlurVariant,
                    "smart_gaps": hyprSmartGaps,
                    "smart_borderless": hyprSmartBorderless,
                    "gesture_workspace_enabled": gestureWorkspaceEnabled,
                    "gesture_workspace_invert": gestureWorkspaceInvert,
                    "app_opacity_browsers": Math.max(50, Math.min(100, Math.round(appOpacityBrowsers))),
                    "app_opacity_discord": Math.max(50, Math.min(100, Math.round(appOpacityDiscord))),
                    "app_opacity_spotify": Math.max(50, Math.min(100, Math.round(appOpacitySpotify))),
                    "app_opacity_telegram": Math.max(50, Math.min(100, Math.round(appOpacityTelegram))),
                    "app_opacity_dolphin": Math.max(50, Math.min(100, Math.round(appOpacityDolphin))),
                    "app_opacity_editors": Math.max(50, Math.min(100, Math.round(appOpacityEditors))),
                    "app_opacity_media": Math.max(50, Math.min(100, Math.round(appOpacityMedia)))
                })
            ];
            hyprRicePersistProc.running = false;
            hyprRicePersistProc.running = true;
        }
    }

    Process {
        id: hyprRicePersistProc

        running: false
        onExited: (exitCode) => {
            if (exitCode === 0) {
                shadowGlowReloadProc.running = false;
                shadowGlowReloadProc.running = true;
            }
        }
    }

    Process {
        id: screenShaderPersistProc

        running: false
        onExited: (exitCode) => {
            if (exitCode === 0) {
                shadowGlowReloadProc.running = false;
                shadowGlowReloadProc.running = true;
            }
        }
    }
}
