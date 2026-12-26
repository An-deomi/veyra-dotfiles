import QtQuick
import qs.Core.Services

// Bar, Island, Convex, Clock, Tray, and Visualizer configuration domain.
QtObject {
    id: cfg

    property bool loaded: false

    signal dirty()

    // Shell surface transparency (independent from application-window opacity)
    property real shellBackgroundOpacity: 0.85

    // Clock & Tray
    property bool clock24h: true
    property bool clockSeconds: false
    property string trayIconSize: "medium"
    readonly property real trayScale: {
        switch (trayIconSize) {
        case "small":
            return 0.85;
        case "large":
            return 1.3;
        case "xlarge":
            return 1.6;
        default:
            return 1;
        }
    }
    property bool clockShowDate: true
    property bool clockWeatherEnabled: false
    property string clockWeatherLocation: ""

    // Independent bar-capsule and desktop music visualizer preferences.
    property bool barMediaVisualizerEnabled: true
    property bool desktopCavaEnabled: false
    property int desktopCavaHeight: 92
    property int desktopCavaWidth: 720
    property int desktopCavaBarCount: 36
    property int desktopCavaSpacing: 4
    property string desktopCavaColorMode: "gradient"
    property string desktopCavaStyle: "wave"
    property bool desktopCavaMirror: true
    property bool desktopCavaGlow: true
    property bool desktopCavaPeakCaps: true
    property bool desktopCavaAnyAudio: false
    property real desktopCavaOpacity: 0.9
    property int desktopCavaBottomMargin: 16

    // Bar style & Island geometry
    property string barStyle: "island"
    readonly property bool barIslandMode: barStyle === "island"
    readonly property bool barConvexMode: barStyle === "convex"
    property bool barIslandExpanded: false
    property string islandRightMode: "auto"
    property string islandAttachment: "floating"
    // Shared Island geometry and independent idle-capsule dimensions.
    // islandWidthScale/islandHeight are retained for migration from older prefs.
    property int islandWidthScale: 100
    property int islandHeight: 32
    property int islandLeftWidthScale: 100
    property int islandLeftHeight: 32
    property int islandCenterWidthScale: 100
    property int islandCenterHeight: 32
    property int islandRightWidthScale: 100
    property int islandRightHeight: 32
    property int islandGap: 10
    property int islandCornerRadius: 16

    // Island surface appearance. Backdrop blur is supplied by Hyprland's
    // layer rule; disabling it makes the surface opaque instead of translucent.
    property bool islandBackdropBlur: true
    property real islandBackgroundOpacity: shellBackgroundOpacity
    property bool islandBorderEnabled: false
    property real islandBorderWidth: 1
    property string islandBorderColorMode: "gradient"
    property bool islandShadowEnabled: true
    property int islandShadowStrength: 65

    // Convex (top-notch) bar geometry and surface.
    property int convexBarHeight: 40
    property int convexTopInset: 0
    property int convexCornerRadius: 16
    property int convexNotchFlare: 18
    property bool convexBackdropBlur: true
    property real convexBackgroundOpacity: shellBackgroundOpacity
    property bool convexBorderEnabled: false
    property real convexBorderWidth: 1
    property string convexBorderColorMode: "gradient"
    property bool convexShadowEnabled: true
    property bool convexFrameEnabled: true
    property int convexFrameSize: 8

    // Configurable idle contents & bar slots
    property string islandLeftWidget: "sysmon"
    property string islandCenterWidget: "clock_workspaces"
    property string barSlotL1: "workspaces"
    property string barSlotL2: "none"
    property string barSlotL3: "none"
    property string barSlotC1: "clock"
    property string barSlotC2: "media"
    property string barSlotR1: "recording"
    property string barSlotR2: "control_center"
    property string barSlotR3: "tray"
    readonly property int barWidgetHeight: 28
    property bool pixelShieroEnabled: true
    property string companionType: "ren"
    property string companionMode: "island"
    property int companionScale: 2
    property bool companionPillBackdrop: true
    property int companionX: 24
    property int companionY: 72
    property bool companionLocked: false
    property bool barKbLayoutBadgeEnabled: true

    function cycleDesktopVisualizerStyle() {
        const order = ["pixel", "wave", "bars", "mirror", "radial"];
        const labels = {
            "pixel": "Pixel Bars",
            "wave": "Liquid Wave",
            "bars": "Bars + Peak Caps",
            "mirror": "Symmetric Horizon",
            "radial": "Radial Halo"
        };
        const idx = order.indexOf(desktopCavaStyle);
        const next = order[(idx + 1) % order.length];
        desktopCavaStyle = next;
        IslandEventService.showEvent("visualizer", "Visualizer Style", labels[next], "music", -1, 1450);
    }

    function writeToPrefs(data) {
        data.shellBackgroundOpacity = cfg.shellBackgroundOpacity;
        data.clock24h = cfg.clock24h;
        data.clockSeconds = cfg.clockSeconds;
        data.trayIconSize = cfg.trayIconSize;
        data.clockShowDate = cfg.clockShowDate;
        data.clockWeatherEnabled = cfg.clockWeatherEnabled;
        data.clockWeatherLocation = cfg.clockWeatherLocation;
        data.barStyle = cfg.barStyle;
        data.barIslandExpanded = cfg.barIslandExpanded;
        data.islandRightMode = cfg.islandRightMode;
        data.islandAttachment = cfg.islandAttachment;
        data.islandLeftWidget = cfg.islandLeftWidget;
        data.islandCenterWidget = cfg.islandCenterWidget;
        data.islandWidthScale = cfg.islandWidthScale;
        data.islandHeight = cfg.islandHeight;
        data.islandLeftWidthScale = cfg.islandLeftWidthScale;
        data.islandLeftHeight = cfg.islandLeftHeight;
        data.islandCenterWidthScale = cfg.islandCenterWidthScale;
        data.islandCenterHeight = cfg.islandCenterHeight;
        data.islandRightWidthScale = cfg.islandRightWidthScale;
        data.islandRightHeight = cfg.islandRightHeight;
        data.islandGap = cfg.islandGap;
        data.islandCornerRadius = cfg.islandCornerRadius;
        data.islandBackdropBlur = cfg.islandBackdropBlur;
        data.islandBackgroundOpacity = cfg.islandBackgroundOpacity;
        data.islandBorderEnabled = cfg.islandBorderEnabled;
        data.islandBorderWidth = cfg.islandBorderWidth;
        data.islandBorderColorMode = cfg.islandBorderColorMode;
        data.islandShadowEnabled = cfg.islandShadowEnabled;
        data.islandShadowStrength = cfg.islandShadowStrength;
        data.convexBarHeight = cfg.convexBarHeight;
        data.convexTopInset = cfg.convexTopInset;
        data.convexCornerRadius = cfg.convexCornerRadius;
        data.convexNotchFlare = cfg.convexNotchFlare;
        data.convexBackdropBlur = cfg.convexBackdropBlur;
        data.convexBackgroundOpacity = cfg.convexBackgroundOpacity;
        data.convexBorderEnabled = cfg.convexBorderEnabled;
        data.convexBorderWidth = cfg.convexBorderWidth;
        data.convexBorderColorMode = cfg.convexBorderColorMode;
        data.convexShadowEnabled = cfg.convexShadowEnabled;
        data.convexFrameEnabled = cfg.convexFrameEnabled;
        data.convexFrameSize = cfg.convexFrameSize;
        data.barSlotL1 = cfg.barSlotL1;
        data.barSlotL2 = cfg.barSlotL2;
        data.barSlotL3 = cfg.barSlotL3;
        data.barSlotC1 = cfg.barSlotC1;
        data.barSlotC2 = cfg.barSlotC2;
        data.barSlotR1 = cfg.barSlotR1;
        data.barSlotR2 = cfg.barSlotR2;
        data.barSlotR3 = cfg.barSlotR3;
        data.barMediaVisualizerEnabled = cfg.barMediaVisualizerEnabled;
        data.desktopCavaEnabled = cfg.desktopCavaEnabled;
        data.desktopCavaHeight = cfg.desktopCavaHeight;
        data.desktopCavaWidth = cfg.desktopCavaWidth;
        data.desktopCavaBarCount = cfg.desktopCavaBarCount;
        data.desktopCavaSpacing = cfg.desktopCavaSpacing;
        data.desktopCavaColorMode = cfg.desktopCavaColorMode;
        data.desktopCavaStyle = cfg.desktopCavaStyle;
        data.desktopCavaMirror = cfg.desktopCavaMirror;
        data.desktopCavaGlow = cfg.desktopCavaGlow;
        data.desktopCavaPeakCaps = cfg.desktopCavaPeakCaps;
        data.desktopCavaAnyAudio = cfg.desktopCavaAnyAudio;
        data.desktopCavaOpacity = cfg.desktopCavaOpacity;
        data.desktopCavaBottomMargin = cfg.desktopCavaBottomMargin;
        data.pixelShieroEnabled = cfg.pixelShieroEnabled;
        data.companionType = cfg.companionType;
        data.companionMode = cfg.companionMode;
        data.companionScale = cfg.companionScale;
        data.companionPillBackdrop = cfg.companionPillBackdrop;
        data.companionX = cfg.companionX;
        data.companionY = cfg.companionY;
        data.companionLocked = cfg.companionLocked;
        data.barKbLayoutBadgeEnabled = cfg.barKbLayoutBadgeEnabled;
    }

    function loadFromPrefs(prefs) {
        if (prefs.barMediaVisualizerEnabled !== undefined)
            cfg.barMediaVisualizerEnabled = Boolean(prefs.barMediaVisualizerEnabled);
        if (prefs.desktopCavaEnabled !== undefined)
            cfg.desktopCavaEnabled = Boolean(prefs.desktopCavaEnabled);
        if (prefs.desktopCavaHeight !== undefined)
            cfg.desktopCavaHeight = Math.max(50, Math.min(300, Math.round(Number(prefs.desktopCavaHeight))));
        if (prefs.desktopCavaWidth !== undefined)
            cfg.desktopCavaWidth = Math.max(300, Math.min(1800, Math.round(Number(prefs.desktopCavaWidth))));
        if (prefs.desktopCavaBarCount !== undefined)
            cfg.desktopCavaBarCount = Math.max(12, Math.min(72, Math.round(Number(prefs.desktopCavaBarCount))));
        if (prefs.desktopCavaSpacing !== undefined)
            cfg.desktopCavaSpacing = Math.max(0, Math.min(12, Math.round(Number(prefs.desktopCavaSpacing))));
        if (["gradient", "accent", "complementary", "rainbow"].indexOf(prefs.desktopCavaColorMode) !== -1)
            cfg.desktopCavaColorMode = prefs.desktopCavaColorMode;
        if (["pixel", "wave", "bars", "mirror", "radial"].indexOf(prefs.desktopCavaStyle) !== -1)
            cfg.desktopCavaStyle = prefs.desktopCavaStyle;
        if (prefs.desktopCavaMirror !== undefined)
            cfg.desktopCavaMirror = Boolean(prefs.desktopCavaMirror);
        if (prefs.desktopCavaGlow !== undefined)
            cfg.desktopCavaGlow = Boolean(prefs.desktopCavaGlow);
        if (prefs.desktopCavaPeakCaps !== undefined)
            cfg.desktopCavaPeakCaps = Boolean(prefs.desktopCavaPeakCaps);
        if (prefs.desktopCavaAnyAudio !== undefined)
            cfg.desktopCavaAnyAudio = Boolean(prefs.desktopCavaAnyAudio);
        if (prefs.desktopCavaOpacity !== undefined)
            cfg.desktopCavaOpacity = Math.max(0.2, Math.min(1.0, Number(prefs.desktopCavaOpacity)));
        if (prefs.desktopCavaBottomMargin !== undefined)
            cfg.desktopCavaBottomMargin = Math.max(0, Math.min(200, Math.round(Number(prefs.desktopCavaBottomMargin))));

        if (prefs.clock24h !== undefined)
            cfg.clock24h = prefs.clock24h;
        if (prefs.clockSeconds !== undefined)
            cfg.clockSeconds = prefs.clockSeconds;
        if (prefs.trayIconSize !== undefined)
            cfg.trayIconSize = prefs.trayIconSize;
        if (prefs.clockShowDate !== undefined)
            cfg.clockShowDate = prefs.clockShowDate;
        if (prefs.clockWeatherEnabled !== undefined)
            cfg.clockWeatherEnabled = prefs.clockWeatherEnabled;
        if (prefs.clockWeatherLocation !== undefined)
            cfg.clockWeatherLocation = prefs.clockWeatherLocation;

        if (prefs.shellBackgroundOpacity !== undefined) {
            const shellOpacity = Number(prefs.shellBackgroundOpacity);
            if (Number.isFinite(shellOpacity))
                cfg.shellBackgroundOpacity = Math.max(0.3, Math.min(1, shellOpacity));
        }
        if (prefs.islandBackgroundOpacity !== undefined) {
            const islandOpacity = Number(prefs.islandBackgroundOpacity);
            if (Number.isFinite(islandOpacity))
                cfg.islandBackgroundOpacity = Math.max(0.3, Math.min(1, islandOpacity));
        }
        if (prefs.islandBackdropBlur !== undefined)
            cfg.islandBackdropBlur = Boolean(prefs.islandBackdropBlur);
        if (prefs.islandBorderEnabled !== undefined)
            cfg.islandBorderEnabled = Boolean(prefs.islandBorderEnabled);
        if (prefs.islandBorderWidth !== undefined) {
            const borderWidth = Number(prefs.islandBorderWidth);
            if (Number.isFinite(borderWidth))
                cfg.islandBorderWidth = Math.max(0.5, Math.min(3, borderWidth));
        }
        if (prefs.islandBorderColorMode !== undefined && ["gradient", "accent", "subtle"].includes(prefs.islandBorderColorMode))
            cfg.islandBorderColorMode = prefs.islandBorderColorMode;
        if (prefs.islandShadowEnabled !== undefined)
            cfg.islandShadowEnabled = Boolean(prefs.islandShadowEnabled);
        if (prefs.islandShadowStrength !== undefined) {
            const shadowStrength = Number(prefs.islandShadowStrength);
            if (Number.isFinite(shadowStrength))
                cfg.islandShadowStrength = Math.max(0, Math.min(100, Math.round(shadowStrength)));
        }

        if (prefs.convexBarHeight !== undefined) {
            const convexHeight = Number(prefs.convexBarHeight);
            if (Number.isFinite(convexHeight))
                cfg.convexBarHeight = Math.max(28, Math.min(56, Math.round(convexHeight)));
        }
        if (prefs.convexTopInset !== undefined) {
            const convexInset = Number(prefs.convexTopInset);
            if (Number.isFinite(convexInset))
                cfg.convexTopInset = Math.max(0, Math.min(12, Math.round(convexInset)));
        }
        if (prefs.convexCornerRadius !== undefined) {
            const convexRadius = Number(prefs.convexCornerRadius);
            if (Number.isFinite(convexRadius))
                cfg.convexCornerRadius = Math.max(0, Math.min(24, Math.round(convexRadius)));
        }
        if (prefs.convexNotchFlare !== undefined) {
            const convexFlare = Number(prefs.convexNotchFlare);
            if (Number.isFinite(convexFlare))
                cfg.convexNotchFlare = Math.max(0, Math.min(32, Math.round(convexFlare)));
        }
        if (prefs.convexBackgroundOpacity !== undefined) {
            const convexOpacity = Number(prefs.convexBackgroundOpacity);
            if (Number.isFinite(convexOpacity))
                cfg.convexBackgroundOpacity = Math.max(0.3, Math.min(1, convexOpacity));
        }
        if (prefs.convexBackdropBlur !== undefined)
            cfg.convexBackdropBlur = Boolean(prefs.convexBackdropBlur);
        if (prefs.convexBorderEnabled !== undefined)
            cfg.convexBorderEnabled = Boolean(prefs.convexBorderEnabled);
        if (prefs.convexBorderWidth !== undefined) {
            const convexBorderWidth = Number(prefs.convexBorderWidth);
            if (Number.isFinite(convexBorderWidth))
                cfg.convexBorderWidth = Math.max(0.5, Math.min(3, convexBorderWidth));
        }
        if (prefs.convexBorderColorMode !== undefined && ["gradient", "accent", "subtle"].includes(prefs.convexBorderColorMode))
            cfg.convexBorderColorMode = prefs.convexBorderColorMode;
        if (prefs.convexShadowEnabled !== undefined)
            cfg.convexShadowEnabled = Boolean(prefs.convexShadowEnabled);
        if (prefs.convexFrameEnabled !== undefined)
            cfg.convexFrameEnabled = Boolean(prefs.convexFrameEnabled);
        if (prefs.convexFrameSize !== undefined) {
            const convexFrameSize = Number(prefs.convexFrameSize);
            if (Number.isFinite(convexFrameSize))
                cfg.convexFrameSize = Math.max(0, Math.min(16, Math.round(convexFrameSize)));
        }

        if (prefs.barStyle === "island" || prefs.barStyle === "convex")
            cfg.barStyle = prefs.barStyle;
        if (prefs.barIslandExpanded !== undefined)
            cfg.barIslandExpanded = prefs.barIslandExpanded;
        if (prefs.islandRightMode !== undefined)
            cfg.islandRightMode = prefs.islandRightMode;
        if (prefs.islandAttachment === "floating" || prefs.islandAttachment === "attached")
            cfg.islandAttachment = prefs.islandAttachment;
        if (prefs.islandLeftWidget !== undefined && ["sysmon", "workspaces"].includes(prefs.islandLeftWidget))
            cfg.islandLeftWidget = prefs.islandLeftWidget;
        if (prefs.islandCenterWidget !== undefined && ["clock", "workspaces", "clock_workspaces"].includes(prefs.islandCenterWidget))
            cfg.islandCenterWidget = prefs.islandCenterWidget;

        if (prefs.islandWidthScale !== undefined) {
            const widthScale = Number(prefs.islandWidthScale);
            if (Number.isFinite(widthScale))
                cfg.islandWidthScale = Math.max(80, Math.min(150, Math.round(widthScale)));
        }
        if (prefs.islandHeight !== undefined) {
            const islandHeight = Number(prefs.islandHeight);
            if (Number.isFinite(islandHeight))
                cfg.islandHeight = Math.max(24, Math.min(48, Math.round(islandHeight)));
        }
        if (prefs.islandGap !== undefined) {
            const islandGap = Number(prefs.islandGap);
            if (Number.isFinite(islandGap))
                cfg.islandGap = Math.max(4, Math.min(24, Math.round(islandGap)));
        }
        if (prefs.islandCornerRadius !== undefined) {
            const islandRadius = Number(prefs.islandCornerRadius);
            if (Number.isFinite(islandRadius))
                cfg.islandCornerRadius = Math.max(8, Math.min(24, Math.round(islandRadius)));
        }

        // Migrate the old shared width/height values to each capsule
        // unless a newer independent value is already stored.
        const legacyIslandWidth = Math.max(70, Math.min(160, Math.round(Number(cfg.islandWidthScale) || 100)));
        const legacyIslandHeight = Math.max(24, Math.min(56, Math.round(Number(cfg.islandHeight) || 32)));
        const capsuleKeys = [
            ["islandLeftWidthScale", "islandLeftHeight"],
            ["islandCenterWidthScale", "islandCenterHeight"],
            ["islandRightWidthScale", "islandRightHeight"]
        ];
        for (let i = 0; i < capsuleKeys.length; i++) {
            const widthKey = capsuleKeys[i][0];
            const heightKey = capsuleKeys[i][1];
            if (prefs[widthKey] !== undefined) {
                const widthValue = Number(prefs[widthKey]);
                if (Number.isFinite(widthValue))
                    cfg[widthKey] = Math.max(70, Math.min(160, Math.round(widthValue)));
            } else {
                cfg[widthKey] = legacyIslandWidth;
            }
            if (prefs[heightKey] !== undefined) {
                const heightValue = Number(prefs[heightKey]);
                if (Number.isFinite(heightValue))
                    cfg[heightKey] = Math.max(24, Math.min(56, Math.round(heightValue)));
            } else {
                cfg[heightKey] = legacyIslandHeight;
            }
        }

        if (prefs.barSlotL1 !== undefined)
            cfg.barSlotL1 = prefs.barSlotL1;
        if (prefs.barSlotL2 !== undefined)
            cfg.barSlotL2 = prefs.barSlotL2;
        if (prefs.barSlotL3 !== undefined)
            cfg.barSlotL3 = prefs.barSlotL3;
        if (prefs.barSlotC1 !== undefined)
            cfg.barSlotC1 = prefs.barSlotC1;
        if (prefs.barSlotC2 !== undefined)
            cfg.barSlotC2 = prefs.barSlotC2;
        if (prefs.barSlotR1 !== undefined)
            cfg.barSlotR1 = prefs.barSlotR1;
        if (prefs.barSlotR2 !== undefined)
            cfg.barSlotR2 = prefs.barSlotR2;
        if (prefs.barSlotR3 !== undefined)
            cfg.barSlotR3 = prefs.barSlotR3;
        if (prefs.pixelShieroEnabled !== undefined)
            cfg.pixelShieroEnabled = Boolean(prefs.pixelShieroEnabled);
        if (["ren", "shiero", "off"].indexOf(prefs.companionType) !== -1)
            cfg.companionType = prefs.companionType;
        else if (prefs.pixelShieroEnabled === false)
            cfg.companionType = "off";
        if (["island", "floating"].indexOf(prefs.companionMode) !== -1)
            cfg.companionMode = prefs.companionMode;
        if (prefs.companionScale !== undefined) {
            const cScale = Number(prefs.companionScale);
            if (Number.isFinite(cScale))
                cfg.companionScale = Math.max(1, Math.min(3, Math.round(cScale)));
        }
        if (prefs.companionPillBackdrop !== undefined)
            cfg.companionPillBackdrop = Boolean(prefs.companionPillBackdrop);
        if (prefs.companionX !== undefined) {
            const cx = Number(prefs.companionX);
            if (Number.isFinite(cx))
                cfg.companionX = Math.max(0, Math.min(8192, Math.round(cx)));
        }
        if (prefs.companionY !== undefined) {
            const cy = Number(prefs.companionY);
            if (Number.isFinite(cy))
                cfg.companionY = Math.max(0, Math.min(8192, Math.round(cy)));
        }
        if (prefs.companionLocked !== undefined)
            cfg.companionLocked = Boolean(prefs.companionLocked);
        if (prefs.barKbLayoutBadgeEnabled !== undefined)
            cfg.barKbLayoutBadgeEnabled = Boolean(prefs.barKbLayoutBadgeEnabled);
    }

    onShellBackgroundOpacityChanged: { if (loaded) dirty(); }
    onTrayIconSizeChanged: { if (loaded) dirty(); }
    onClock24hChanged: { if (loaded) dirty(); }
    onClockSecondsChanged: { if (loaded) dirty(); }
    onClockShowDateChanged: { if (loaded) dirty(); }
    onClockWeatherEnabledChanged: { if (loaded) dirty(); }
    onClockWeatherLocationChanged: { if (loaded) dirty(); }
    onBarMediaVisualizerEnabledChanged: { if (loaded) dirty(); }
    onDesktopCavaEnabledChanged: { if (loaded) dirty(); }
    onDesktopCavaHeightChanged: { if (loaded) dirty(); }
    onDesktopCavaWidthChanged: { if (loaded) dirty(); }
    onDesktopCavaBarCountChanged: { if (loaded) dirty(); }
    onDesktopCavaSpacingChanged: { if (loaded) dirty(); }
    onDesktopCavaColorModeChanged: { if (loaded) dirty(); }
    onDesktopCavaStyleChanged: { if (loaded) dirty(); }
    onDesktopCavaMirrorChanged: { if (loaded) dirty(); }
    onDesktopCavaGlowChanged: { if (loaded) dirty(); }
    onDesktopCavaPeakCapsChanged: { if (loaded) dirty(); }
    onDesktopCavaAnyAudioChanged: { if (loaded) dirty(); }
    onDesktopCavaOpacityChanged: { if (loaded) dirty(); }
    onDesktopCavaBottomMarginChanged: { if (loaded) dirty(); }
    onBarStyleChanged: { if (loaded) dirty(); }
    onBarIslandExpandedChanged: { if (loaded) dirty(); }
    onIslandRightModeChanged: { if (loaded) dirty(); }
    onIslandAttachmentChanged: { if (loaded) dirty(); }
    onIslandLeftWidgetChanged: { if (loaded) dirty(); }
    onIslandCenterWidgetChanged: { if (loaded) dirty(); }
    onBarSlotL1Changed: { if (loaded) dirty(); }
    onBarSlotL2Changed: { if (loaded) dirty(); }
    onBarSlotL3Changed: { if (loaded) dirty(); }
    onBarSlotC1Changed: { if (loaded) dirty(); }
    onBarSlotC2Changed: { if (loaded) dirty(); }
    onBarSlotR1Changed: { if (loaded) dirty(); }
    onBarSlotR2Changed: { if (loaded) dirty(); }
    onBarSlotR3Changed: { if (loaded) dirty(); }
    onIslandWidthScaleChanged: { if (loaded) dirty(); }
    onIslandHeightChanged: { if (loaded) dirty(); }
    onIslandGapChanged: { if (loaded) dirty(); }
    onIslandCornerRadiusChanged: { if (loaded) dirty(); }
    onIslandLeftWidthScaleChanged: { if (loaded) dirty(); }
    onIslandLeftHeightChanged: { if (loaded) dirty(); }
    onIslandCenterWidthScaleChanged: { if (loaded) dirty(); }
    onIslandCenterHeightChanged: { if (loaded) dirty(); }
    onIslandRightWidthScaleChanged: { if (loaded) dirty(); }
    onIslandRightHeightChanged: { if (loaded) dirty(); }
    onIslandBackdropBlurChanged: { if (loaded) dirty(); }
    onIslandBackgroundOpacityChanged: { if (loaded) dirty(); }
    onIslandBorderEnabledChanged: { if (loaded) dirty(); }
    onIslandBorderWidthChanged: { if (loaded) dirty(); }
    onIslandBorderColorModeChanged: { if (loaded) dirty(); }
    onIslandShadowEnabledChanged: { if (loaded) dirty(); }
    onIslandShadowStrengthChanged: { if (loaded) dirty(); }
    onConvexBarHeightChanged: { if (loaded) dirty(); }
    onConvexTopInsetChanged: { if (loaded) dirty(); }
    onConvexCornerRadiusChanged: { if (loaded) dirty(); }
    onConvexNotchFlareChanged: { if (loaded) dirty(); }
    onConvexBackdropBlurChanged: { if (loaded) dirty(); }
    onConvexBackgroundOpacityChanged: { if (loaded) dirty(); }
    onConvexBorderEnabledChanged: { if (loaded) dirty(); }
    onConvexBorderWidthChanged: { if (loaded) dirty(); }
    onConvexBorderColorModeChanged: { if (loaded) dirty(); }
    onConvexShadowEnabledChanged: { if (loaded) dirty(); }
    onConvexFrameEnabledChanged: { if (loaded) dirty(); }
    onConvexFrameSizeChanged: { if (loaded) dirty(); }
    onPixelShieroEnabledChanged: { if (loaded) dirty(); }
    onCompanionTypeChanged: { if (loaded) dirty(); }
    onCompanionModeChanged: { if (loaded) dirty(); }
    onCompanionScaleChanged: { if (loaded) dirty(); }
    onCompanionPillBackdropChanged: { if (loaded) dirty(); }
    onCompanionXChanged: { if (loaded) dirty(); }
    onCompanionYChanged: { if (loaded) dirty(); }
    onCompanionLockedChanged: { if (loaded) dirty(); }
    onBarKbLayoutBadgeEnabledChanged: { if (loaded) dirty(); }
}
