import QtQuick
import QtQuick.Layouts
import Quickshell.Io

// Native Veyra v2 Desktop Widget adapter for ovestokke/pixel-weather (MIT License).
// Powered by the bundled static Rust engine from ovestokke/noctalia-plugins.
// Weather data: MET Norway Locationforecast 2.0 (CC BY 4.0).
// Pure QtQuick + QtQuick.Layouts + Quickshell.Io; zero Noctalia imports, zero qs.Core.
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property string pluginDir: (pluginApi && pluginApi.pluginDir) ? String(pluginApi.pluginDir) : ""
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && (eco.isMax || eco.ecoMax))
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Live Matugen / Veyra tokens with safe fallbacks prior to pluginApi injection
    readonly property color colSurface0: tokens ? tokens.surface0 : (colors ? colors.opaqueBg : "#111018")
    readonly property color colSurface1: tokens ? tokens.surface1 : (colors ? colors.bgSecondary : "#1b1826")
    readonly property color colSurface2: tokens ? tokens.surface2 : (colors ? colors.bgTertiary : "#252136")
    readonly property color colSurfaceAccent: tokens ? tokens.surfaceAccentWarm : (colors ? colors.bgAccent : "#31244a")
    readonly property color colText: tokens ? tokens.textPrimary : (colors ? colors.fg : "#e8e3f5")
    readonly property color colMuted: tokens ? tokens.textMuted : (colors ? colors.muted : "#9c95b0")
    readonly property color colAccent: tokens ? tokens.accent : (colors ? colors.accent : "#a77ef5")
    readonly property color colAccentAlt: tokens ? tokens.accentComplementary : (colors ? colors.accentComplementary : "#f57eb6")
    readonly property color colOutline: tokens ? tokens.outlineStrong : (colors ? colors.border : "#5c5375")
    readonly property color colOutlineContrast: tokens ? tokens.outlineContrast : "#0b0910"
    readonly property color colShadow: tokens ? tokens.hardShadowColor : "#b8000000"
    readonly property color colDanger: tokens ? tokens.danger : "#f38ba8"
    readonly property string fontDisplay: tokens ? tokens.displayFontFamily : "monospace"
    readonly property string fontBody: tokens ? tokens.fontFamily : "sans-serif"

    readonly property var motifs: ["fjord", "bryggene", "tjern"]
    readonly property var presetCities: [
        { "city": "Damascus", "latitude": 33.5138, "longitude": 36.2765 },
        { "city": "Auto", "isAuto": true },
        { "city": "Trondheim", "latitude": 63.4305, "longitude": 10.3951 },
        { "city": "Oslo", "latitude": 59.9139, "longitude": 10.7522 },
        { "city": "Bergen", "latitude": 60.3913, "longitude": 5.3221 },
        { "city": "Tromsø", "latitude": 69.6492, "longitude": 18.9553 },
        { "city": "Reykjavik", "latitude": 64.1466, "longitude": -21.9426 },
        { "city": "Edinburgh", "latitude": 55.9533, "longitude": -3.1883 },
        { "city": "Tokyo", "latitude": 35.6762, "longitude": 139.6503 },
        { "city": "London", "latitude": 51.5072, "longitude": -0.1276 }
    ]

    // Persisted settings (Damascus default)
    property string motif: "fjord"
    property string cityName: "Damascus"
    property bool autoLocation: false
    property real latitude: 33.5138
    property real longitude: 36.2765
    property string tempUnit: "c"
    property bool useMet: true

    // Runtime state
    property bool initialized: false
    property bool startupDone: false
    property bool cityPickerOpen: false
    property bool geoAttempted: false
    property var activeGeoXhr: null
    property string lastError: ""
    property bool hasFrame: false
    property bool useSlotA: true
    property int frameCount: 0
    property var statusData: null
    property var hourlyList: []
    property var selectedUnix: null
    property bool bridgeWantedConfigDirty: false
    property string _lastBridgeKey: ""

    readonly property bool playbackPaused: !root.visible || root.ecoMax || root.desktopCovered || root.cityPickerOpen || root.pluginDir === ""
    readonly property var themePalette: {
        const t = root.statusData && root.statusData.theme;
        if (t && typeof t === "object")
            return t;
        return null;
    }
    readonly property color panelSurface: validHex(themePalette ? themePalette.surface : "") ? themePalette.surface : "#162736"
    readonly property color panelRaised: validHex(themePalette ? themePalette.raised : "") ? themePalette.raised : "#39485c"
    readonly property color panelFg: validHex(themePalette ? themePalette.foreground : "") ? themePalette.foreground : "#fff0cf"
    readonly property color panelMuted: validHex(themePalette ? themePalette.muted : "") ? themePalette.muted : "#b9cbd5"
    readonly property color panelTemp: validHex(themePalette ? themePalette.temperature : "") ? themePalette.temperature : "#efab72"
    readonly property color panelPrecip: validHex(themePalette ? themePalette.precipitation : "") ? themePalette.precipitation : "#75c9df"
    readonly property color panelSelect: validHex(themePalette ? themePalette.selection : "") ? themePalette.selection : "#fff0cf"
    readonly property color panelDivider: validHex(themePalette ? themePalette.divider : "") ? themePalette.divider : "#39485c"

    readonly property var currentWeather: root.statusData && root.statusData.weather ? root.statusData.weather : null
    readonly property var activeObservation: {
        if (root.selectedUnix !== null && root.hourlyList && root.hourlyList.length > 0) {
            for (let i = 0; i < root.hourlyList.length; i++) {
                const h = root.hourlyList[i];
                if (h && h.forecast_at_unix === root.selectedUnix)
                    return h;
            }
        }
        return root.currentWeather;
    }

    implicitWidth: 320
    implicitHeight: 324

    function validHex(s) {
        return typeof s === "string" && /^#[0-9a-fA-F]{6}$/.test(s);
    }

    function playTick() {
        if (root.pluginApi && typeof root.pluginApi.playUiSound === "function")
            root.pluginApi.playUiSound("ui-tick");
    }

    function persistData(patch) {
        if (root.pluginApi && typeof root.pluginApi.updateWidgetData === "function")
            root.pluginApi.updateWidgetData(patch);
    }

    function motifLabel(m) {
        if (m === "bryggene")
            return "BRYGGENE";
        if (m === "tjern")
            return "TJERN";
        return "FJORD";
    }

    function formatTemp(cVal) {
        const c = Number(cVal);
        if (!Number.isFinite(c))
            return "--";
        if (root.tempUnit === "k")
            return Math.round(c + 273.15) + "K";
        const r = Math.round(c);
        return (r === 0 ? 0 : r) + "°";
    }

    function formatHourLabel(unixSec) {
        const d = new Date(Number(unixSec) * 1000);
        const hh = d.getHours();
        return (hh < 10 ? "0" : "") + hh;
    }

    function formatSelectedTime(unixSec) {
        const d = new Date(Number(unixSec) * 1000);
        const dd = d.getDate();
        const mo = d.getMonth() + 1;
        const hh = d.getHours();
        const mm = d.getMinutes();
        return (dd < 10 ? "0" : "") + dd + "." + (mo < 10 ? "0" : "") + mo
            + " " + (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm;
    }

    function bridgeKey() {
        return [
            root.pluginDir,
            root.motif,
            root.latitude.toFixed(4),
            root.longitude.toFixed(4),
            root.cityName,
            root.tempUnit,
            root.useMet ? "met" : "offline"
        ].join("|");
    }

    function buildBridgeCommand() {
        const mode = root.useMet ? "met" : "offline";
        return [
            "python3",
            root.pluginDir + "/nordic_bridge.py",
            "--binary", root.pluginDir + "/bin/pixel-weather-linux-x86_64",
            "--motif", root.motif,
            "--lat", root.latitude.toFixed(4),
            "--lon", root.longitude.toFixed(4),
            "--place-label", root.cityName || "Damascus",
            "--temp-unit", root.tempUnit,
            "--mode", mode,
            "--fps", "6.0"
        ];
    }

    function stopBridge() {
        restartTimer.stop();
        if (bridgeProc.running) {
            try {
                bridgeProc.write("quit\n");
            } catch (err) {
                // Ignore broken pipe if child already exited.
            }
            bridgeProc.running = false;
        }
    }

    function startOrRestartBridge(forceRestart) {
        if (!root.initialized || root.playbackPaused) {
            root.stopBridge();
            return;
        }
        const key = root.bridgeKey();
        if (!forceRestart && bridgeProc.running && key === root._lastBridgeKey)
            return;
        root.stopBridge();
        root._lastBridgeKey = key;
        root.lastError = "";
        bridgeProc.command = root.buildBridgeCommand();
        bridgeProc.running = true;
    }

    function scheduleBridgeRestart() {
        if (!root.initialized)
            return;
        if (root.playbackPaused) {
            root.stopBridge();
            return;
        }
        restartTimer.restart();
    }

    function sendHourSelection(unixSec) {
        root.selectedUnix = unixSec;
        if (!bridgeProc.running)
            return;
        const msg = unixSec === null ? "hour now\n" : ("hour " + Math.round(Number(unixSec)) + "\n");
        try {
            bridgeProc.write(msg);
        } catch (err) {
            console.warn("nordic-weather: could not send hour selection:", err);
        }
    }

    function syncFromWidgetData() {
        const wd = (root.pluginApi && root.pluginApi.widgetData && typeof root.pluginApi.widgetData === "object")
            ? root.pluginApi.widgetData
            : root.widgetData;
        if (!wd || typeof wd !== "object")
            return false;

        let changed = false;
        if (typeof wd.motif === "string") {
            const norm = wd.motif.toLowerCase();
            if (root.motifs.indexOf(norm) !== -1 && norm !== root.motif) {
                root.motif = norm;
                changed = true;
            }
        }
        if (typeof wd.tempUnit === "string") {
            const u = wd.tempUnit.toLowerCase() === "k" ? "k" : "c";
            if (u !== root.tempUnit) {
                root.tempUnit = u;
                changed = true;
            }
        }
        if (typeof wd.useMet === "boolean" && wd.useMet !== root.useMet) {
            root.useMet = wd.useMet;
            changed = true;
        }

        const rawCity = typeof wd.city === "string" ? wd.city.trim() : "";
        const nextLat = Number(wd.latitude);
        const nextLon = Number(wd.longitude);
        const validCoords = Number.isFinite(nextLat) && Number.isFinite(nextLon)
            && Math.abs(nextLat) <= 90 && Math.abs(nextLon) <= 180
            && (Math.abs(nextLat) > 0.001 || Math.abs(nextLon) > 0.001);
        const shouldGeo = wd.autoLocation === true || rawCity.toLowerCase() === "auto";

        if (shouldGeo && !validCoords) {
            root.autoLocation = true;
            root.cityName = "Auto";
        } else {
            root.autoLocation = wd.autoLocation === true;
            if (rawCity !== "" && rawCity !== root.cityName) {
                root.cityName = rawCity;
                changed = true;
            }
            if (validCoords && (Math.abs(nextLat - root.latitude) > 0.0005 || Math.abs(nextLon - root.longitude) > 0.0005)) {
                root.latitude = nextLat;
                root.longitude = nextLon;
                changed = true;
            }
        }

        if (changed && root.startupDone)
            root.scheduleBridgeRestart();

        return shouldGeo && !validCoords;
    }

    function abortGeoRequest() {
        if (root.activeGeoXhr) {
            const prev = root.activeGeoXhr;
            root.activeGeoXhr = null;
            try {
                prev.onreadystatechange = null;
                prev.onerror = null;
                prev.abort();
            } catch (err) {
                // Ignore abort errors.
            }
        }
    }

    function tryGeoUrl(url, fallbackUrl) {
        root.abortGeoRequest();
        const xhr = new XMLHttpRequest();
        root.activeGeoXhr = xhr;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || root.activeGeoXhr !== xhr)
                return;
            root.activeGeoXhr = null;
            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    if (data && data.success !== false) {
                        const lat = Number(data.latitude !== undefined ? data.latitude : data.lat);
                        const lon = Number(data.longitude !== undefined ? data.longitude : data.lon);
                        if (Number.isFinite(lat) && Number.isFinite(lon) && Math.abs(lat) <= 90 && Math.abs(lon) <= 180) {
                            const name = (typeof data.city === "string" && data.city.trim() !== "")
                                ? data.city.trim()
                                : ((typeof data.region === "string" && data.region.trim() !== "") ? data.region.trim() : "Local");
                            root.autoLocation = true;
                            root.cityName = name;
                            root.latitude = Math.round(lat * 10000) / 10000;
                            root.longitude = Math.round(lon * 10000) / 10000;
                            root.persistData({
                                "autoLocation": true,
                                "city": root.cityName,
                                "latitude": root.latitude,
                                "longitude": root.longitude
                            });
                            root.scheduleBridgeRestart();
                            return;
                        }
                    }
                } catch (err) {
                    console.warn("nordic-weather: geo parse error:", err);
                }
            }
            if (fallbackUrl !== "")
                root.tryGeoUrl(fallbackUrl, "");
            else
                root.lastError = "Auto location failed";
        };

        xhr.onerror = function() {
            if (root.activeGeoXhr !== xhr)
                return;
            root.activeGeoXhr = null;
            if (fallbackUrl !== "")
                root.tryGeoUrl(fallbackUrl, "");
            else
                root.lastError = "Auto location failed";
        };

        try {
            xhr.open("GET", url);
            xhr.send();
        } catch (err) {
            root.activeGeoXhr = null;
            if (fallbackUrl !== "")
                root.tryGeoUrl(fallbackUrl, "");
        }
    }

    function resolveAutoLocation(force) {
        if (root.geoAttempted && !force)
            return;
        root.geoAttempted = true;
        root.tryGeoUrl("https://get.geojs.io/v1/ip/geo.json", "https://ipwho.is/");
    }

    function cycleMotif() {
        root.playTick();
        const idx = root.motifs.indexOf(root.motif);
        const next = root.motifs[(idx + 1) % root.motifs.length];
        root.motif = next;
        root.selectedUnix = null;
        root.persistData({ "motif": next });
        root.scheduleBridgeRestart();
    }

    function toggleUnit() {
        root.playTick();
        const next = root.tempUnit === "k" ? "c" : "k";
        root.tempUnit = next;
        root.persistData({ "tempUnit": next });
        root.scheduleBridgeRestart();
    }

    function toggleMetSource() {
        root.playTick();
        const next = !root.useMet;
        root.useMet = next;
        root.selectedUnix = null;
        if (!next) {
            root.hourlyList = [];
        }
        root.persistData({ "useMet": next });
        root.scheduleBridgeRestart();
    }

    function selectCity(entry) {
        if (!entry)
            return;
        root.playTick();
        root.cityPickerOpen = false;
        root.selectedUnix = null;
        if (entry.isAuto) {
            root.autoLocation = true;
            root.resolveAutoLocation(true);
            return;
        }
        root.autoLocation = false;
        root.cityName = String(entry.city);
        root.latitude = Number(entry.latitude);
        root.longitude = Number(entry.longitude);
        root.persistData({
            "autoLocation": false,
            "city": root.cityName,
            "latitude": root.latitude,
            "longitude": root.longitude
        });
        root.scheduleBridgeRestart();
    }

    function handleBridgeLine(line) {
        const trimmed = String(line || "").trim();
        if (trimmed === "")
            return;
        let msg = null;
        try {
            msg = JSON.parse(trimmed);
        } catch (err) {
            return;
        }
        if (!msg || typeof msg !== "object")
            return;
        if (msg.type === "frame" && typeof msg.path === "string" && msg.path !== "") {
            const url = "file://" + msg.path;
            if (root.useSlotA) {
                frameB.source = "";
                frameB.source = url;
                root.useSlotA = false;
            } else {
                frameA.source = "";
                frameA.source = url;
                root.useSlotA = true;
            }
            root.hasFrame = true;
            root.frameCount += 1;
            if (root.frameCount === 1)
                console.log("nordic-weather: first frame rendered", root.motif, root.cityName);
            root.lastError = "";
        } else if (msg.type === "status" && msg.data && typeof msg.data === "object") {
            root.statusData = msg.data;
            const rawHours = Array.isArray(msg.data.hourly) ? msg.data.hourly : [];
            const nextHours = [];
            for (let i = 0; i < rawHours.length && nextHours.length < 24; i++) {
                const h = rawHours[i];
                if (h && typeof h.forecast_at_unix === "number" && typeof h.temperature_c === "number")
                    nextHours.push(h);
            }
            root.hourlyList = nextHours;
            if (typeof msg.data.selected_at_unix === "number")
                root.selectedUnix = msg.data.selected_at_unix;
            else
                root.selectedUnix = null;
        } else if (msg.type === "error" && typeof msg.message === "string") {
            root.lastError = msg.message;
            console.warn("nordic-weather bridge error:", msg.message);
        }
    }

    function startInitial() {
        if (!root.initialized || root.startupDone)
            return;
        if (root.pluginDir === "")
            return;
        root.startupDone = true;
        const needsGeo = root.syncFromWidgetData();
        if (needsGeo)
            root.resolveAutoLocation(false);
        root.startOrRestartBridge(true);
    }

    onPluginApiChanged: {
        if (root.pluginApi && root.initialized)
            root.startInitial();
    }
    onPlaybackPausedChanged: {
        if (!root.initialized || !root.startupDone)
            return;
        if (root.playbackPaused)
            root.stopBridge();
        else
            root.scheduleBridgeRestart();
    }
    onEditModeChanged: {
        if (root.editMode)
            root.cityPickerOpen = false;
    }

    Connections {
        target: root.pluginApi
        function onWidgetDataChanged() {
            root.syncFromWidgetData();
        }
    }

    Component.onCompleted: {
        root.initialized = true;
        if (root.pluginApi && root.pluginDir !== "")
            root.startInitial();
        else
            bootTimer.restart();
    }

    Component.onDestruction: {
        root.abortGeoRequest();
        root.stopBridge();
    }

    Timer {
        id: bootTimer

        interval: 120
        repeat: false
        onTriggered: root.startInitial()
    }

    Timer {
        id: restartTimer

        interval: 60
        repeat: false
        onTriggered: root.startOrRestartBridge(true)
    }

    Process {
        id: bridgeProc

        stdinEnabled: true
        onExited: function(exitCode) {
            if (exitCode !== 0 && !root.playbackPaused && root.lastError === "")
                root.lastError = "Renderer exited (" + exitCode + ")";
        }

        stdout: SplitParser {
            splitMarker: "\n"
            onRead: function(line) {
                root.handleBridgeLine(line);
            }
        }
    }

    // Hard-offset Neo-Cartoon shadow strictly inside declared 320x324 bounds.
    Rectangle {
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Main Neo-Cartoon card chassis
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.panelSurface
        border.width: 2
        border.color: root.selectedUnix !== null ? root.colAccent : root.colOutline
        clip: true

        HoverHandler {
            id: cardHover
        }

        // Top 312x232 scene viewport (double-buffered ping-pong Image, zero flicker)
        Item {
            id: sceneViewport

            x: 2
            y: 2
            width: Math.max(0, parent.width - 4)
            height: 232
            clip: true

            Image {
                id: frameA

                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: false
                mipmap: false
                cache: false
                asynchronous: false
                visible: root.hasFrame && root.useSlotA
            }

            Image {
                id: frameB

                anchors.fill: parent
                fillMode: Image.PreserveAspectFit
                smooth: false
                mipmap: false
                cache: false
                asynchronous: false
                visible: root.hasFrame && !root.useSlotA
            }

            // Loading / error placeholder before first frame arrives
            Rectangle {
                anchors.fill: parent
                color: root.panelSurface
                visible: !root.hasFrame

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 24
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: root.lastError !== "" ? root.lastError : ("Starting " + root.motifLabel(root.motif) + "...")
                    font.family: root.fontDisplay
                    font.pixelSize: 10
                    font.bold: true
                    color: root.lastError !== "" ? root.colDanger : root.panelMuted
                }
            }

            // Status badges when paused or in Eco Max
            Row {
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.margins: 8
                spacing: 4
                visible: root.ecoMax || root.desktopCovered || root.lastError !== ""
                z: 6

                Rectangle {
                    visible: root.ecoMax
                    implicitWidth: ecoLbl.implicitWidth + 8
                    implicitHeight: 14
                    radius: 0
                    color: root.colSurface0
                    border.width: 1
                    border.color: root.colAccentAlt

                    Text {
                        id: ecoLbl

                        anchors.centerIn: parent
                        text: "ECO"
                        font.family: root.fontDisplay
                        font.pixelSize: 7
                        font.bold: true
                        color: root.colAccentAlt
                    }
                }

                Rectangle {
                    visible: root.desktopCovered && !root.ecoMax
                    implicitWidth: pauseLbl.implicitWidth + 8
                    implicitHeight: 14
                    radius: 0
                    color: root.colSurface0
                    border.width: 1
                    border.color: root.colOutline

                    Text {
                        id: pauseLbl

                        anchors.centerIn: parent
                        text: "PAUSED"
                        font.family: root.fontDisplay
                        font.pixelSize: 7
                        font.bold: true
                        color: root.panelMuted
                    }
                }
            }

            // Hover-only quick pills along bottom edge of scene
            RowLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 6
                height: 20
                spacing: 4
                z: 8

                Row {
                    id: hoverPills

                    spacing: 4
                    opacity: ((cardHover.hovered || root.cityPickerOpen) && !root.editMode) ? 1.0 : 0.0
                    visible: opacity > 0.01

                    Behavior on opacity {
                        enabled: !root.ecoMax
                        NumberAnimation { duration: 120 }
                    }

                    // Scene motif pill (Fjord / Bryggene / Tjern)
                    Rectangle {
                        implicitWidth: motifLbl.implicitWidth + 10
                        implicitHeight: 19
                        radius: 0
                        color: motifMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                        border.width: 1
                        border.color: motifMouse.containsMouse ? root.colAccent : root.colOutline

                        Text {
                            id: motifLbl

                            anchors.centerIn: parent
                            text: root.motifLabel(root.motif)
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colAccent
                        }

                        MouseArea {
                            id: motifMouse

                            anchors.fill: parent
                            enabled: !root.editMode && hoverPills.opacity > 0.1
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.cycleMotif()
                        }
                    }

                    // City picker pill
                    Rectangle {
                        implicitWidth: Math.min(92, cityLbl.implicitWidth + 10)
                        implicitHeight: 19
                        radius: 0
                        color: root.cityPickerOpen
                            ? root.colAccent
                            : (cityMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0)
                        border.width: 1
                        border.color: root.cityPickerOpen || cityMouse.containsMouse ? root.colAccent : root.colOutline

                        Text {
                            id: cityLbl

                            anchors.centerIn: parent
                            width: Math.min(implicitWidth, parent.width - 8)
                            text: root.cityName.toUpperCase() + " ▾"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.cityPickerOpen ? root.colSurface0 : root.colText
                            elide: Text.ElideRight
                        }

                        MouseArea {
                            id: cityMouse

                            anchors.fill: parent
                            enabled: !root.editMode && hoverPills.opacity > 0.1
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                root.playTick();
                                root.cityPickerOpen = !root.cityPickerOpen;
                            }
                        }
                    }

                    // Unit toggle pill (°C / K)
                    Rectangle {
                        implicitWidth: unitLbl.implicitWidth + 10
                        implicitHeight: 19
                        radius: 0
                        color: unitMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                        border.width: 1
                        border.color: unitMouse.containsMouse ? root.colAccent : root.colOutline

                        Text {
                            id: unitLbl

                            anchors.centerIn: parent
                            text: root.tempUnit === "k" ? "K" : "°C"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colText
                        }

                        MouseArea {
                            id: unitMouse

                            anchors.fill: parent
                            enabled: !root.editMode && hoverPills.opacity > 0.1
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.toggleUnit()
                        }
                    }

                    // MET Norway / Astro-only source pill
                    Rectangle {
                        implicitWidth: srcLbl.implicitWidth + 10
                        implicitHeight: 19
                        radius: 0
                        color: srcMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                        border.width: 1
                        border.color: root.useMet ? root.colAccentAlt : root.colOutline

                        Text {
                            id: srcLbl

                            anchors.centerIn: parent
                            text: root.useMet ? "MET" : "ASTRO"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.useMet ? root.colAccentAlt : root.panelMuted
                        }

                        MouseArea {
                            id: srcMouse

                            anchors.fill: parent
                            enabled: !root.editMode && hoverPills.opacity > 0.1
                            hoverEnabled: enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: root.toggleMetSource()
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Persistent NOW reset chip when previewing an hourly bar
                Rectangle {
                    visible: root.selectedUnix !== null && !root.editMode && !root.cityPickerOpen
                    implicitWidth: nowBtnLbl.implicitWidth + 10
                    implicitHeight: 19
                    radius: 0
                    color: nowBtnMouse.containsMouse ? root.colAccent : root.colSurface0
                    border.width: 1
                    border.color: root.colAccent

                    Text {
                        id: nowBtnLbl

                        anchors.centerIn: parent
                        text: "NOW ↺"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: nowBtnMouse.containsMouse ? root.colSurface0 : root.colText
                    }

                    MouseArea {
                        id: nowBtnMouse

                        anchors.fill: parent
                        enabled: !root.editMode && root.selectedUnix !== null && !root.cityPickerOpen
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.playTick();
                            root.sendHourSelection(null);
                        }
                    }
                }
            }
        }

        // Divider between scene and hourly panel
        Rectangle {
            x: 2
            y: 234
            width: Math.max(0, parent.width - 4)
            height: 1
            color: root.panelDivider
        }

        // Bottom 312x83 interactive hourly forecast panel styled from Rust status.theme
        Item {
            id: hourlyPanel

            x: 2
            y: 235
            width: Math.max(0, parent.width - 4)
            height: Math.max(0, parent.height - 237)

            RowLayout {
                x: 8
                y: 4
                width: Math.max(0, parent.width - 16)
                height: 15
                spacing: 8

                Text {
                    text: root.selectedUnix !== null
                        ? root.formatSelectedTime(root.selectedUnix)
                        : (root.useMet ? "NOW" : "LOCAL SUN & MOON")
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.panelFg
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: root.activeObservation !== null && typeof root.activeObservation.temperature_c === "number"
                    text: root.activeObservation ? root.formatTemp(root.activeObservation.temperature_c) : ""
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    font.bold: true
                    color: root.panelTemp
                }

                Text {
                    visible: root.activeObservation !== null && typeof root.activeObservation.precipitation_mm_per_hour === "number"
                    text: root.activeObservation ? (Number(root.activeObservation.precipitation_mm_per_hour).toFixed(1) + " mm/h") : ""
                    font.family: root.fontDisplay
                    font.pixelSize: 9
                    color: root.panelPrecip
                }

                Text {
                    text: root.useMet ? "MET" : "ASTRO"
                    font.family: root.fontDisplay
                    font.pixelSize: 7
                    font.bold: true
                    color: root.panelMuted
                }
            }

            // Hourly temperature (warm) & precipitation (blue) bars
            Item {
                id: barsContainer

                x: 8
                y: 22
                width: Math.max(0, parent.width - 16)
                height: 56
                visible: root.hourlyList.length > 0

                readonly property var bounds: {
                    const list = root.hourlyList;
                    let lo = 999;
                    let hi = -999;
                    let peak = 1;
                    for (let i = 0; i < list.length; i++) {
                        const h = list[i];
                        if (h.temperature_c < lo) lo = h.temperature_c;
                        if (h.temperature_c > hi) hi = h.temperature_c;
                        if (h.precipitation_mm_per_hour > peak) peak = h.precipitation_mm_per_hour;
                    }
                    if (lo > hi) { lo = 0; hi = 10; }
                    return { "lo": lo, "hi": hi, "peak": Math.max(1, peak) };
                }

                Row {
                    anchors.fill: parent
                    spacing: 0

                    Repeater {
                        model: root.hourlyList.length

                        delegate: Item {
                            id: barCol

                            required property int index
                            readonly property var entry: root.hourlyList[index]
                            readonly property bool isNow: Boolean(root.currentWeather && entry && entry.forecast_at_unix === root.currentWeather.forecast_at_unix)
                            readonly property bool isSelected: (root.selectedUnix === null && isNow) || (entry && entry.forecast_at_unix === root.selectedUnix)
                            readonly property int tempH: entry
                                ? Math.round(6 + 32 * (entry.temperature_c - barsContainer.bounds.lo) / Math.max(1, barsContainer.bounds.hi - barsContainer.bounds.lo))
                                : 6
                            readonly property int rainH: (entry && entry.precipitation_mm_per_hour > 0)
                                ? Math.max(2, Math.round(36 * entry.precipitation_mm_per_hour / barsContainer.bounds.peak))
                                : 0

                            width: Math.floor(barsContainer.width / Math.max(1, root.hourlyList.length))
                            height: barsContainer.height

                            Rectangle {
                                anchors.fill: parent
                                color: barCol.isSelected ? root.panelRaised : "transparent"
                            }

                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 15
                                spacing: 1

                                Rectangle {
                                    width: 5
                                    height: barCol.tempH
                                    anchors.bottom: parent.bottom
                                    color: barCol.isSelected ? root.panelSelect : root.panelTemp
                                }

                                Rectangle {
                                    visible: barCol.rainH > 0
                                    width: 3
                                    height: barCol.rainH
                                    anchors.bottom: parent.bottom
                                    color: root.panelPrecip
                                }
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 3
                                visible: barCol.isNow || barCol.isSelected || (barCol.index % 4 === 0)
                                text: barCol.isNow ? "N" : (barCol.entry ? root.formatHourLabel(barCol.entry.forecast_at_unix) : "")
                                font.family: root.fontDisplay
                                font.pixelSize: 7
                                font.bold: barCol.isSelected
                                color: barCol.isSelected ? root.panelSelect : root.panelMuted
                            }

                            Rectangle {
                                visible: barCol.isSelected
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                height: 2
                                color: root.panelSelect
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !root.editMode && !root.cityPickerOpen && Boolean(barCol.entry)
                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: {
                                    root.playTick();
                                    if (barCol.isNow)
                                        root.sendHourSelection(null);
                                    else
                                        root.sendHourSelection(barCol.entry.forecast_at_unix);
                                }
                            }
                        }
                    }
                }
            }

            // Fallback copy when in ASTRO mode or awaiting first MET response
            Text {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: 8
                width: parent.width - 24
                horizontalAlignment: Text.AlignHCenter
                visible: root.hourlyList.length === 0
                text: !root.useMet
                    ? "Astro lighting only · hover scene → MET for forecasts"
                    : (root.lastError !== "" ? root.lastError : "Loading MET Norway forecast...")
                font.family: root.fontDisplay
                font.pixelSize: 8
                color: root.panelMuted
                wrapMode: Text.WordWrap
            }
        }

        // Mouse-only in-card City Picker Overlay
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            visible: root.cityPickerOpen && !root.editMode
            color: root.colSurface1
            z: 20

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 12
                spacing: 8

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "NORDIC WEATHER · CITY"
                        font.family: root.fontDisplay
                        font.pixelSize: 10
                        font.bold: true
                        color: root.colAccent
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: 20
                        implicitHeight: 20
                        radius: 0
                        color: closeMouse.containsMouse ? root.colDanger : root.colSurface2
                        border.width: 1
                        border.color: closeMouse.containsMouse ? root.colOutlineContrast : root.colOutline

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            font.family: root.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: closeMouse.containsMouse ? root.colSurface0 : root.colText
                        }

                        MouseArea {
                            id: closeMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playTick();
                                root.cityPickerOpen = false;
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.presetCities

                        delegate: Rectangle {
                            id: cityChoice

                            required property var modelData
                            readonly property bool isAutoEntry: Boolean(modelData.isAuto)
                            readonly property bool selected: cityChoice.isAutoEntry
                                ? root.autoLocation
                                : (!root.autoLocation && root.cityName === String(modelData.city))

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 0
                            color: cityChoice.selected
                                ? root.colAccent
                                : (cityChoiceMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2)
                            border.width: 2
                            border.color: cityChoice.selected
                                ? root.colOutlineContrast
                                : (cityChoiceMouse.containsMouse ? root.colAccent : root.colOutline)

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                text: cityChoice.isAutoEntry
                                    ? "◎ AUTO (IP)"
                                    : String(cityChoice.modelData.city).toUpperCase()
                                font.family: root.fontDisplay
                                font.pixelSize: 8
                                font.bold: true
                                color: cityChoice.selected ? root.colSurface0 : root.colText
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: cityChoiceMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.selectCity(cityChoice.modelData)
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: "MET Norway (CC BY 4.0) · ovestokke/pixel-weather (MIT)"
                    font.family: root.fontBody
                    font.pixelSize: 7
                    color: root.colMuted
                    elide: Text.ElideRight
                }
            }
        }
    }
}
