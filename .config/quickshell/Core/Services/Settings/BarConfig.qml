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
    // Dynamic reorderable bar widget lanes & per-instance config map.
    // Legacy barSlot*, islandLeftWidget, and islandRightMode are retained for
    // backward compatibility and migrated automatically in loadFromPrefs().
    property var barWidgetsLeft: ["workspaces"]
    property var barWidgetsCenter: ["clock", "media"]
    property var barWidgetsRight: ["recording", "control_center", "tray"]
    property var islandLeftWidgets: ["sysmon"]
    property var islandRightWidgets: ["auto_media"]
    property var barWidgetConfigs: ({})
    readonly property int barWidgetHeight: 28
    property bool pixelShieroEnabled: true
    property string companionType: "shiero"
    property string companionMode: "island"
    property int companionScale: 2
    property bool companionPillBackdrop: true
    property int companionX: 24
    property int companionY: 72
    property bool companionLocked: false
    property bool barKbLayoutBadgeEnabled: true
    property var hiddenTrayApps: ["antigravity"]

    function isTrayItemHidden(trayItem) {
        if (!trayItem || !Array.isArray(cfg.hiddenTrayApps) || cfg.hiddenTrayApps.length === 0)
            return false;
        const fields = [
            trayItem.id,
            trayItem.title,
            trayItem.tooltipTitle,
            trayItem.iconName
        ].filter(function(v) { return v !== undefined && v !== null && String(v).trim() !== ""; })
         .map(function(v) { return String(v).toLowerCase(); })
         .join(" ");
        if (fields === "")
            return false;
        for (let i = 0; i < cfg.hiddenTrayApps.length; i++) {
            const needle = String(cfg.hiddenTrayApps[i] || "").trim().toLowerCase();
            if (needle !== "" && fields.includes(needle))
                return true;
        }
        return false;
    }

    function baseWidgetType(instanceId) {
        return String(instanceId || "").split("#")[0].trim();
    }

    function isPlainObject(val) {
        return val !== null && typeof val === "object" && !Array.isArray(val);
    }

    function sanitizeWidgetList(raw) {
        if (!Array.isArray(raw))
            return [];
        const out = [];
        const seen = {};
        for (let i = 0; i < raw.length; i++) {
            const entry = String(raw[i] || "").trim();
            if (entry === "")
                continue;
            const base = baseWidgetType(entry);
            if (base === "" || base === "none")
                continue;
            if (seen[entry])
                continue;
            seen[entry] = true;
            out.push(entry);
        }
        return out;
    }

    function sanitizeWidgetConfigs(raw) {
        if (!isPlainObject(raw))
            return ({});
        const out = {};
        const keys = Object.keys(raw);
        for (let i = 0; i < keys.length; i++) {
            const k = String(keys[i] || "").trim();
            if (k === "" || !isPlainObject(raw[keys[i]]))
                continue;
            const src = raw[keys[i]];
            const copy = {};
            const pKeys = Object.keys(src);
            for (let j = 0; j < pKeys.length; j++) {
                const pk = pKeys[j];
                const v = src[pk];
                const t = typeof v;
                if (t === "string" || t === "number" || t === "boolean")
                    copy[pk] = v;
            }
            out[k] = copy;
        }
        return out;
    }

    function defaultLaneWidgets(laneId) {
        switch (laneId) {
        case "left":
            return ["workspaces"];
        case "center":
            return ["clock", "media"];
        case "right":
            return ["recording", "control_center", "tray"];
        case "island_left":
            return ["sysmon"];
        case "island_right":
            return ["auto_media"];
        default:
            return [];
        }
    }

    function getLaneWidgets(laneId) {
        switch (laneId) {
        case "left":
            return Array.isArray(cfg.barWidgetsLeft) ? cfg.barWidgetsLeft : [];
        case "center":
            return Array.isArray(cfg.barWidgetsCenter) ? cfg.barWidgetsCenter : [];
        case "right":
            return Array.isArray(cfg.barWidgetsRight) ? cfg.barWidgetsRight : [];
        case "island_left":
            return Array.isArray(cfg.islandLeftWidgets) ? cfg.islandLeftWidgets : [];
        case "island_right":
            return Array.isArray(cfg.islandRightWidgets) ? cfg.islandRightWidgets : [];
        default:
            return [];
        }
    }

    function setLaneWidgets(laneId, list) {
        const clean = sanitizeWidgetList(list);
        switch (laneId) {
        case "left":
            cfg.barWidgetsLeft = clean;
            cfg.barSlotL1 = clean.length > 0 ? baseWidgetType(clean[0]) : "none";
            cfg.barSlotL2 = clean.length > 1 ? baseWidgetType(clean[1]) : "none";
            cfg.barSlotL3 = clean.length > 2 ? baseWidgetType(clean[2]) : "none";
            break;
        case "center":
            cfg.barWidgetsCenter = clean;
            cfg.barSlotC1 = clean.length > 0 ? baseWidgetType(clean[0]) : "none";
            cfg.barSlotC2 = clean.length > 1 ? baseWidgetType(clean[1]) : "none";
            break;
        case "right":
            cfg.barWidgetsRight = clean;
            cfg.barSlotR1 = clean.length > 0 ? baseWidgetType(clean[0]) : "none";
            cfg.barSlotR2 = clean.length > 1 ? baseWidgetType(clean[1]) : "none";
            cfg.barSlotR3 = clean.length > 2 ? baseWidgetType(clean[2]) : "none";
            break;
        case "island_left":
            cfg.islandLeftWidgets = clean;
            if (clean.length > 0) {
                const firstLeft = baseWidgetType(clean[0]);
                if (firstLeft === "sysmon" || firstLeft === "workspaces")
                    cfg.islandLeftWidget = firstLeft;
            }
            break;
        case "island_right":
            cfg.islandRightWidgets = clean;
            if (clean.length > 0) {
                const firstRight = baseWidgetType(clean[0]);
                if (firstRight === "auto_media")
                    cfg.islandRightMode = "auto";
                else if (firstRight === "media")
                    cfg.islandRightMode = "music";
                else if (firstRight === "control_center")
                    cfg.islandRightMode = "control_center";
            }
            break;
        }
    }

    function allUsedInstanceIds() {
        const used = {};
        const lanes = ["left", "center", "right", "island_left", "island_right"];
        for (let i = 0; i < lanes.length; i++) {
            const list = getLaneWidgets(lanes[i]);
            for (let j = 0; j < list.length; j++)
                used[list[j]] = true;
        }
        if (isPlainObject(cfg.barWidgetConfigs)) {
            const keys = Object.keys(cfg.barWidgetConfigs);
            for (let k = 0; k < keys.length; k++)
                used[keys[k]] = true;
        }
        return used;
    }

    function allocateWidgetInstanceId(widgetType) {
        const base = baseWidgetType(widgetType);
        if (base === "" || base === "none")
            return "";
        const used = allUsedInstanceIds();
        if (!used[base])
            return base;
        let idx = 2;
        while (used[base + "#" + idx])
            idx += 1;
        return base + "#" + idx;
    }

    function addBarWidget(laneId, widgetType, initialConfig) {
        const instanceId = allocateWidgetInstanceId(widgetType);
        if (instanceId === "")
            return "";
        const nextList = getLaneWidgets(laneId).slice();
        nextList.push(instanceId);
        setLaneWidgets(laneId, nextList);
        if (isPlainObject(initialConfig))
            setWidgetConfig(instanceId, initialConfig);
        return instanceId;
    }

    function removeBarWidget(laneId, index) {
        const current = getLaneWidgets(laneId);
        const idx = Number(index);
        if (!Number.isInteger(idx) || idx < 0 || idx >= current.length)
            return false;
        const nextList = current.slice();
        const removed = nextList.splice(idx, 1)[0];
        setLaneWidgets(laneId, nextList);
        if (removed && findLaneForWidget(removed) === "" && isPlainObject(cfg.barWidgetConfigs) && cfg.barWidgetConfigs[removed] !== undefined) {
            const nextConfigs = Object.assign({}, cfg.barWidgetConfigs);
            delete nextConfigs[removed];
            cfg.barWidgetConfigs = nextConfigs;
        }
        return true;
    }

    function moveBarWidget(laneId, index, delta) {
        const current = getLaneWidgets(laneId);
        const idx = Number(index);
        const d = Number(delta);
        if (!Number.isInteger(idx) || !Number.isInteger(d) || d === 0)
            return false;
        const target = idx + d;
        if (idx < 0 || idx >= current.length || target < 0 || target >= current.length)
            return false;
        const nextList = current.slice();
        const moved = nextList.splice(idx, 1)[0];
        nextList.splice(target, 0, moved);
        setLaneWidgets(laneId, nextList);
        return true;
    }

    function getWidgetConfig(instanceId) {
        if (!isPlainObject(cfg.barWidgetConfigs))
            return ({});
        const entry = cfg.barWidgetConfigs[instanceId];
        return isPlainObject(entry) ? entry : ({});
    }

    function setWidgetConfig(instanceId, patch) {
        const id = String(instanceId || "").trim();
        if (id === "" || !isPlainObject(patch))
            return;
        const nextConfigs = isPlainObject(cfg.barWidgetConfigs) ? Object.assign({}, cfg.barWidgetConfigs) : ({});
        const currentEntry = isPlainObject(nextConfigs[id]) ? Object.assign({}, nextConfigs[id]) : ({});
        const keys = Object.keys(patch);
        for (let i = 0; i < keys.length; i++)
            currentEntry[keys[i]] = patch[keys[i]];
        nextConfigs[id] = currentEntry;
        cfg.barWidgetConfigs = nextConfigs;
    }

    function resetLaneWidgets(laneId) {
        setLaneWidgets(laneId, defaultLaneWidgets(laneId));
    }

    function findLaneForWidget(instanceId) {
        const id = String(instanceId || "").trim();
        if (id === "")
            return "";
        const lanes = ["left", "center", "right", "island_left", "island_right"];
        for (let i = 0; i < lanes.length; i++) {
            const list = getLaneWidgets(lanes[i]);
            if (list.indexOf(id) !== -1)
                return lanes[i];
        }
        return "";
    }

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
        data.barWidgetsLeft = sanitizeWidgetList(cfg.barWidgetsLeft);
        data.barWidgetsCenter = sanitizeWidgetList(cfg.barWidgetsCenter);
        data.barWidgetsRight = sanitizeWidgetList(cfg.barWidgetsRight);
        data.islandLeftWidgets = sanitizeWidgetList(cfg.islandLeftWidgets);
        data.islandRightWidgets = sanitizeWidgetList(cfg.islandRightWidgets);
        data.barWidgetConfigs = sanitizeWidgetConfigs(cfg.barWidgetConfigs);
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
        data.hiddenTrayApps = Array.isArray(cfg.hiddenTrayApps) ? cfg.hiddenTrayApps : [];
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

        // Load dynamic widget arrays, migrating legacy slot/capsule keys when absent.
        if (Array.isArray(prefs.barWidgetsLeft))
            cfg.barWidgetsLeft = sanitizeWidgetList(prefs.barWidgetsLeft);
        else
            cfg.barWidgetsLeft = sanitizeWidgetList([cfg.barSlotL1, cfg.barSlotL2, cfg.barSlotL3]);

        if (Array.isArray(prefs.barWidgetsCenter))
            cfg.barWidgetsCenter = sanitizeWidgetList(prefs.barWidgetsCenter);
        else
            cfg.barWidgetsCenter = sanitizeWidgetList([cfg.barSlotC1, cfg.barSlotC2]);

        if (Array.isArray(prefs.barWidgetsRight))
            cfg.barWidgetsRight = sanitizeWidgetList(prefs.barWidgetsRight);
        else
            cfg.barWidgetsRight = sanitizeWidgetList([cfg.barSlotR1, cfg.barSlotR2, cfg.barSlotR3]);

        if (Array.isArray(prefs.islandLeftWidgets))
            cfg.islandLeftWidgets = sanitizeWidgetList(prefs.islandLeftWidgets);
        else
            cfg.islandLeftWidgets = sanitizeWidgetList([cfg.islandLeftWidget || "sysmon"]);

        if (Array.isArray(prefs.islandRightWidgets)) {
            cfg.islandRightWidgets = sanitizeWidgetList(prefs.islandRightWidgets);
        } else if (cfg.islandRightMode === "music") {
            cfg.islandRightWidgets = ["media"];
        } else if (cfg.islandRightMode === "control_center") {
            cfg.islandRightWidgets = ["control_center"];
        } else {
            cfg.islandRightWidgets = ["auto_media"];
        }

        if (isPlainObject(prefs.barWidgetConfigs))
            cfg.barWidgetConfigs = sanitizeWidgetConfigs(prefs.barWidgetConfigs);
        else
            cfg.barWidgetConfigs = ({});

        if (prefs.pixelShieroEnabled !== undefined)
            cfg.pixelShieroEnabled = Boolean(prefs.pixelShieroEnabled);
        if (["shiero", "kuro", "off"].indexOf(prefs.companionType) !== -1)
            cfg.companionType = prefs.companionType;
        else if (prefs.companionType === "ren")
            cfg.companionType = "shiero";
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
        if (Array.isArray(prefs.hiddenTrayApps)) {
            cfg.hiddenTrayApps = prefs.hiddenTrayApps
                .map(function(v) { return String(v || "").trim().toLowerCase(); })
                .filter(function(v) { return v !== ""; });
        }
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
    onBarWidgetsLeftChanged: { if (loaded) dirty(); }
    onBarWidgetsCenterChanged: { if (loaded) dirty(); }
    onBarWidgetsRightChanged: { if (loaded) dirty(); }
    onIslandLeftWidgetsChanged: { if (loaded) dirty(); }
    onIslandRightWidgetsChanged: { if (loaded) dirty(); }
    onBarWidgetConfigsChanged: { if (loaded) dirty(); }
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
    onHiddenTrayAppsChanged: { if (loaded) dirty(); }
}
