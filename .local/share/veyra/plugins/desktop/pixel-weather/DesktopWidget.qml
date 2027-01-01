import QtQuick
import QtQuick.Layouts
import "PixelWeatherEngine.js" as Engine

// Native Veyra v2 Desktop Widget port of ravenZ3/pixel-weather (0e442b9, MIT License).
// Pure QtQuick + QtQuick.Layouts + QML Canvas using color-bucketed horizontal
// run-length fillRect() rendering (no putImageData / CanvasImageData issues).
Item {
    id: root

    property var pluginApi: null

    readonly property var tokens: pluginApi ? pluginApi.tokens : null
    readonly property var colors: pluginApi ? pluginApi.colors : null
    readonly property var theme: pluginApi ? pluginApi.theme : null
    readonly property var eco: pluginApi ? pluginApi.eco : null
    readonly property bool editMode: Boolean(pluginApi && pluginApi.editMode)
    readonly property bool ecoMax: Boolean(eco && eco.isMax)
    readonly property bool desktopCovered: Boolean(eco && eco.desktopCovered)
    readonly property var widgetData: (pluginApi && pluginApi.widgetData && typeof pluginApi.widgetData === "object")
        ? pluginApi.widgetData
        : ({})

    // Live Matugen / Veyra tokens with safe fallbacks before pluginApi injection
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

    // Mouse-clickable preset cities (DesktopWidgetsLayer uses WlrKeyboardFocus.None).
    // Includes an optional Auto IP-geolocation entry so VPN users stay on Damascus by default.
    readonly property var presetCities: [
        { "city": "Damascus", "latitude": 33.5138, "longitude": 36.2765 },
        { "city": "Auto", "isAuto": true },
        { "city": "Seattle", "latitude": 47.61, "longitude": -122.33 },
        { "city": "Edinburgh", "latitude": 55.95, "longitude": -3.19 },
        { "city": "Tokyo", "latitude": 35.68, "longitude": 139.65 },
        { "city": "Reykjavik", "latitude": 64.15, "longitude": -21.94 },
        { "city": "Zurich", "latitude": 47.37, "longitude": 8.54 },
        { "city": "San Francisco", "latitude": 37.77, "longitude": -122.42 },
        { "city": "New York", "latitude": 40.71, "longitude": -74.01 },
        { "city": "London", "latitude": 51.51, "longitude": -0.13 }
    ]

    readonly property var scenePickerEntries: {
        const list = [{ "isAuto": true, "kind": "auto" }];
        const order = Engine.SCENE_ORDER || [];
        for (let i = 0; i < order.length; i++)
            list.push({ "isAuto": false, "kind": order[i] });
        return list;
    }

    // Persisted widget settings (defaults to Damascus, Syria)
    property string sceneKind: "coast"
    property bool autoScene: false
    property string cityName: "Damascus"
    property bool autoLocation: false
    property bool hasValidCoords: true
    property real latitude: 33.5138
    property real longitude: 36.2765
    property bool useFahrenheit: false
    property bool use24Hour: false

    // Forecast & animation state
    property var engineState: null
    property var forecastHours: []
    property string forecastDateStr: ""
    property real sunriseHour: 6.5
    property real sunsetHour: 18.2
    property int utcOffsetSeconds: 0
    property int liveHour: (new Date()).getHours()
    property real shownHour: (new Date()).getHours()
    property real targetHour: (new Date()).getHours()
    property double lastEaseEpochMs: 0
    property real currentAnchorMinutes: -1
    property double currentAnchorEpochMs: 0
    property bool hasLiveCurrent: false
    property real liveCurrentTemp: 14
    property int liveCurrentCode: 0
    property int liveCurrentIsDay: 1
    property real liveCurrentWind: 8
    property bool isPinnedPreview: false
    property bool hoverScrubbing: false
    readonly property bool isPreviewing: root.isPinnedPreview || root.hoverScrubbing
    property string displayTempDigits: "14"
    property string prevTempDigits: ""
    property real tempRollProgress: 1.0
    property bool hasLiveData: false
    property bool isOffline: false
    property bool isFetching: false
    property bool cityPickerOpen: false
    property bool scenePickerOpen: false
    property real animClock: 0
    property int forecastVersion: 0
    property var activeXhr: null
    property var activeGeoXhr: null
    property bool geoAttempted: false
    property bool initialized: false
    property bool startupStarted: false
    property real fetchedLat: 999
    property real fetchedLon: 999

    readonly property int activeHour: Math.max(0, Math.min(23, Math.round(root.shownHour)))
    readonly property var activeEntry: (root.forecastHours && root.forecastHours.length === 24)
        ? root.forecastHours[root.activeHour]
        : ({ "temp": 14, "code": 0, "wind": 8 })
    readonly property real activeTemp: (!root.isPreviewing && root.hasLiveCurrent)
        ? root.liveCurrentTemp
        : (root.activeEntry ? Number(root.activeEntry.temp) : 14)
    readonly property int activeCode: (!root.isPreviewing && root.hasLiveCurrent)
        ? root.liveCurrentCode
        : (root.activeEntry ? Number(root.activeEntry.code) : 0)
    readonly property real activeWind: (!root.isPreviewing && root.hasLiveCurrent)
        ? root.liveCurrentWind
        : (root.activeEntry && Number.isFinite(Number(root.activeEntry.wind)) ? Number(root.activeEntry.wind) : 8)
    readonly property string currentTempDigits: root.formatTemp(root.activeTemp)
    readonly property string activeDesc: Engine.describeWeather(root.activeCode, root.activeHour, root.sunriseHour, root.sunsetHour, root.use24Hour)
    readonly property string activeIconKind: Engine.weatherIconKind(root.activeCode, root.activeHour, root.sunriseHour, root.sunsetHour)
    readonly property int activeSceneIdx: Engine.sceneFor(root.activeCode, root.activeHour, root.sunriseHour, root.sunsetHour)
    readonly property bool activeDimmed: Engine.isDimmed(root.activeCode, root.activeHour, root.sunriseHour, root.sunsetHour)
    readonly property bool isWetWeather: {
        const m = Engine.moodFor(root.activeCode, root.activeHour, root.sunriseHour, root.sunsetHour);
        return m.rain > 0 || m.snow > 0;
    }

    // Scene-matched palette so the bottom forecast strip continues the foreground silhouette seamlessly.
    readonly property var scenePalette: {
        const _s = root.sceneKind;
        const _v = root.forecastVersion;
        if (root.engineState)
            return Engine.getScenePalette(root.engineState, root.activeSceneIdx, root.activeDimmed);
        void _s;
        void _v;
        return { "panel": "#133f61", "future": "#1f7dbb", "past": "#8accdf", "text": "#fdf3dc" };
    }
    readonly property color scenePanelColor: root.scenePalette.panel
    readonly property color sceneFutureColor: root.scenePalette.future
    readonly property color scenePastColor: root.scenePalette.past
    readonly property color sceneTextColor: root.scenePalette.text

    readonly property real minTemp: {
        const _v = root.forecastVersion;
        if (!root.forecastHours || root.forecastHours.length < 24)
            return 8 + (_v * 0);
        let lo = Number(root.forecastHours[0].temp);
        for (let i = 1; i < 24; i++) {
            const v = Number(root.forecastHours[i].temp);
            if (v < lo)
                lo = v;
        }
        return lo + (_v * 0);
    }

    readonly property real maxTemp: {
        const _v = root.forecastVersion;
        if (!root.forecastHours || root.forecastHours.length < 24)
            return 18 + (_v * 0);
        let hi = Number(root.forecastHours[0].temp);
        for (let i = 1; i < 24; i++) {
            const v = Number(root.forecastHours[i].temp);
            if (v > hi)
                hi = v;
        }
        return hi + (_v * 0);
    }

    implicitWidth: 296
    implicitHeight: 298

    function formatTemp(celsius) {
        const c = Number(celsius);
        if (!Number.isFinite(c))
            return "--";
        return String(Math.round(root.useFahrenheit ? (c * 1.8 + 32) : c));
    }

    function playTick() {
        if (root.pluginApi && typeof root.pluginApi.playUiSound === "function")
            root.pluginApi.playUiSound("ui-tick");
    }

    function persistData(patch) {
        if (root.pluginApi && typeof root.pluginApi.updateWidgetData === "function")
            root.pluginApi.updateWidgetData(patch);
    }

    function requestAllRepaints() {
        sceneCanvas.requestPaint();
        weatherIconCanvas.requestPaint();
        barsCanvas.requestPaint();
    }

    function setTargetHour(nextHour, immediate) {
        const clamped = Math.max(0, Math.min(23, Number(nextHour)));
        if (!Number.isFinite(clamped))
            return;
        root.targetHour = clamped;
        if (immediate || root.ecoMax || root.desktopCovered || Math.abs(clamped - root.shownHour) < 0.015) {
            root.shownHour = clamped;
            root.lastEaseEpochMs = 0;
            root.requestAllRepaints();
        } else if (root.lastEaseEpochMs <= 0) {
            root.lastEaseEpochMs = Date.now();
        }
    }

    function localDateStringFromEpoch(ms) {
        const shifted = new Date(ms + root.utcOffsetSeconds * 1000);
        const y = shifted.getUTCFullYear();
        const m = shifted.getUTCMonth() + 1;
        const d = shifted.getUTCDate();
        return y + "-" + (m < 10 ? "0" : "") + m + "-" + (d < 10 ? "0" : "") + d;
    }

    function parseIsoHour(isoStr, fallback) {
        if (typeof isoStr !== "string")
            return fallback;
        const idx = isoStr.indexOf("T");
        if (idx === -1)
            return fallback;
        const parts = isoStr.slice(idx + 1).split(":");
        const hh = Number(parts[0]);
        const mm = Number(parts[1]);
        if (!Number.isFinite(hh) || !Number.isFinite(mm))
            return fallback;
        return hh + (mm / 60.0);
    }

    function updateLiveHourFromClock() {
        let nextHour = (new Date()).getHours();
        let rolledDay = false;
        if (root.hasLiveData && root.currentAnchorEpochMs > 0 && root.currentAnchorMinutes >= 0) {
            const elapsedMin = Math.max(0, (Date.now() - root.currentAnchorEpochMs) / 60000.0);
            const totalMin = root.currentAnchorMinutes + elapsedMin;
            nextHour = ((Math.floor(totalMin / 60.0) % 24) + 24) % 24;
            if (totalMin >= 1440)
                rolledDay = true;
        }
        if (root.hasLiveData && root.forecastDateStr !== "" && root.localDateStringFromEpoch(Date.now()) !== root.forecastDateStr)
            rolledDay = true;
        if (rolledDay && !root.isFetching && root.hasValidCoords)
            root.fetchForecast();
        if (nextHour !== root.liveHour) {
            root.liveHour = nextHour;
            if (!root.isPreviewing)
                root.setTargetHour(root.liveHour, false);
        } else if (!root.isPreviewing && Math.abs(root.targetHour - root.liveHour) >= 0.015) {
            root.setTargetHour(root.liveHour, false);
        }
    }

    function applyFallbackData() {
        const fb = Engine.fallbackForecast();
        root.forecastHours = fb.hours;
        root.forecastDateStr = "";
        root.sunriseHour = fb.sunrise;
        root.sunsetHour = fb.sunset;
        root.utcOffsetSeconds = fb.utcOffset;
        root.hasLiveCurrent = false;
        root.currentAnchorMinutes = -1;
        root.currentAnchorEpochMs = 0;
        root.forecastVersion += 1;
        root.updateLiveHourFromClock();
        if (!root.isPreviewing)
            root.setTargetHour(root.liveHour, true);
        root.requestAllRepaints();
    }

    function hasNonZeroCoords(lat, lon) {
        return Number.isFinite(lat) && Number.isFinite(lon)
            && (Math.abs(lat) > 0.001 || Math.abs(lon) > 0.001);
    }

    function syncFromWidgetData() {
        const wd = (root.pluginApi && root.pluginApi.widgetData && typeof root.pluginApi.widgetData === "object")
            ? root.pluginApi.widgetData
            : root.widgetData;
        if (!wd || typeof wd !== "object")
            return false;

        let coordsChanged = false;
        let sceneChanged = false;

        if (typeof wd.autoScene === "boolean")
            root.autoScene = wd.autoScene;
        if (typeof wd.scene === "string") {
            const norm = Engine.normalizeScene(wd.scene);
            if (norm !== root.sceneKind) {
                root.sceneKind = norm;
                sceneChanged = true;
            }
        }
        if (typeof wd.useFahrenheit === "boolean")
            root.useFahrenheit = wd.useFahrenheit;
        if (typeof wd.use24Hour === "boolean")
            root.use24Hour = wd.use24Hour;

        const rawCity = typeof wd.city === "string" ? wd.city.trim() : "";
        const nextLat = Number(wd.latitude);
        const nextLon = Number(wd.longitude);
        const validCoords = root.hasNonZeroCoords(nextLat, nextLon);
        const cityIsAuto = rawCity.toLowerCase() === "auto";
        const flagAuto = wd.autoLocation === true;
        const shouldGeo = cityIsAuto || (flagAuto && !validCoords);

        if (shouldGeo) {
            root.autoLocation = true;
            if (cityIsAuto && !validCoords) {
                root.cityName = "Auto";
                root.hasValidCoords = false;
            } else if (validCoords) {
                root.cityName = rawCity;
                if (!root.hasValidCoords || Math.abs(nextLat - root.latitude) > 0.001 || Math.abs(nextLon - root.longitude) > 0.001) {
                    root.latitude = nextLat;
                    root.longitude = nextLon;
                    coordsChanged = true;
                }
                root.hasValidCoords = true;
            }
        } else if (rawCity === "" && !validCoords) {
            // Unset/empty widgetData falls back to Damascus instead of IP geolocation.
            root.autoLocation = false;
            root.cityName = "Damascus";
            if (!root.hasValidCoords || Math.abs(33.5138 - root.latitude) > 0.001 || Math.abs(36.2765 - root.longitude) > 0.001) {
                root.latitude = 33.5138;
                root.longitude = 36.2765;
                coordsChanged = true;
            }
            root.hasValidCoords = true;
        } else {
            root.autoLocation = flagAuto;
            if (rawCity !== "")
                root.cityName = rawCity;
            if (validCoords) {
                if (!root.hasValidCoords || Math.abs(nextLat - root.latitude) > 0.001 || Math.abs(nextLon - root.longitude) > 0.001) {
                    root.latitude = nextLat;
                    root.longitude = nextLon;
                    coordsChanged = true;
                }
                root.hasValidCoords = true;
            }
        }

        if (root.autoScene) {
            const matched = Engine.sceneForCity(root.cityName);
            if (matched !== root.sceneKind) {
                root.sceneKind = matched;
                sceneChanged = true;
            }
        }

        if (sceneChanged && root.engineState) {
            Engine.setScene(root.engineState, root.sceneKind);
            sceneCanvas.requestPaint();
        }
        if (root.startupStarted && coordsChanged && root.hasValidCoords)
            root.fetchForecast();

        return shouldGeo;
    }

    function startInitialLoad() {
        if (root.startupStarted || !root.initialized)
            return;
        root.startupStarted = true;
        const needsGeo = root.syncFromWidgetData();
        if (needsGeo && !root.hasValidCoords)
            root.resolveAutoLocation(false);
        else
            root.fetchForecast();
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
                // Ignore abort errors on already-finished requests.
            }
        }
    }

    function abortPendingRequest() {
        root.abortGeoRequest();
        if (root.activeXhr) {
            const prev = root.activeXhr;
            root.activeXhr = null;
            try {
                prev.onreadystatechange = null;
                prev.onerror = null;
                prev.abort();
            } catch (err) {
                // Ignore abort errors on already-finished requests.
            }
        }
    }

    function tryGeoUrl(url, fallbackUrl) {
        root.abortGeoRequest();
        root.isFetching = true;
        const xhr = new XMLHttpRequest();
        root.activeGeoXhr = xhr;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (root.activeGeoXhr !== xhr)
                return;
            root.activeGeoXhr = null;

            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    if (data && data.success !== false) {
                        const lat = Number(data.latitude !== undefined ? data.latitude : data.lat);
                        const lon = Number(data.longitude !== undefined ? data.longitude : data.lon);
                        if (root.hasNonZeroCoords(lat, lon)) {
                            const roundedLat = Math.round(lat * 100) / 100;
                            const roundedLon = Math.round(lon * 100) / 100;
                            const rawName = (typeof data.city === "string" && data.city.trim() !== "")
                                ? data.city.trim()
                                : ((typeof data.region === "string" && data.region.trim() !== "")
                                    ? data.region.trim()
                                    : ((typeof data.country === "string" && data.country.trim() !== "")
                                        ? data.country.trim()
                                        : "Local"));
                            root.autoLocation = true;
                            root.cityName = rawName;
                            root.latitude = roundedLat;
                            root.longitude = roundedLon;
                            root.hasValidCoords = true;
                            root.isOffline = false;
                            root.persistData({
                                "autoLocation": true,
                                "city": rawName,
                                "latitude": roundedLat,
                                "longitude": roundedLon
                            });
                            root.applyAutoSceneIfEnabled();
                            console.log("pixel-weather: auto-location resolved", rawName, roundedLat, roundedLon);
                            root.fetchForecast();
                            return;
                        }
                    }
                } catch (err) {
                    console.warn("pixel-weather: geolocation parse error:", err);
                }
            }

            if (fallbackUrl !== "") {
                root.tryGeoUrl(fallbackUrl, "");
            } else {
                root.isFetching = false;
                root.isOffline = true;
                root.updateLiveHourFromClock();
            }
        };

        xhr.onerror = function() {
            if (root.activeGeoXhr !== xhr)
                return;
            root.activeGeoXhr = null;
            if (fallbackUrl !== "") {
                root.tryGeoUrl(fallbackUrl, "");
            } else {
                root.isFetching = false;
                root.isOffline = true;
                root.updateLiveHourFromClock();
            }
        };

        try {
            xhr.open("GET", url);
            xhr.send();
        } catch (err) {
            root.activeGeoXhr = null;
            if (fallbackUrl !== "") {
                root.tryGeoUrl(fallbackUrl, "");
            } else {
                root.isFetching = false;
                root.isOffline = true;
            }
        }
    }

    function resolveAutoLocation(force) {
        if (root.geoAttempted && !force)
            return;
        root.geoAttempted = true;
        root.tryGeoUrl("https://get.geojs.io/v1/ip/geo.json", "https://ipwho.is/");
    }

    function fetchForecast() {
        if (!root.hasValidCoords)
            return;
        if (root.activeXhr) {
            const prev = root.activeXhr;
            root.activeXhr = null;
            try {
                prev.onreadystatechange = null;
                prev.onerror = null;
                prev.abort();
            } catch (err) {
                // Ignore abort errors on already-finished requests.
            }
        }
        const reqLat = root.latitude;
        const reqLon = root.longitude;
        const url = "https://api.open-meteo.com/v1/forecast?latitude="
            + encodeURIComponent(reqLat.toFixed(4))
            + "&longitude=" + encodeURIComponent(reqLon.toFixed(4))
            + "&hourly=temperature_2m,weather_code,wind_speed_10m&current=temperature_2m,weather_code,wind_speed_10m,is_day&daily=sunrise,sunset&timezone=auto&forecast_days=1";

        root.isFetching = true;
        const xhr = new XMLHttpRequest();
        root.activeXhr = xhr;

        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            if (root.activeXhr !== xhr)
                return;
            root.activeXhr = null;
            root.isFetching = false;

            if (xhr.status >= 200 && xhr.status < 300) {
                try {
                    const data = JSON.parse(xhr.responseText);
                    if (!data || !data.hourly || !data.daily)
                        throw new Error("Missing forecast sections");
                    const temps = data.hourly.temperature_2m;
                    const codes = data.hourly.weather_code;
                    const winds = Array.isArray(data.hourly.wind_speed_10m) ? data.hourly.wind_speed_10m : null;
                    const rises = data.daily.sunrise;
                    const sets = data.daily.sunset;
                    if (!Array.isArray(temps) || !Array.isArray(codes) || temps.length < 24 || codes.length < 24)
                        throw new Error("Incomplete hourly arrays");

                    const nextHours = [];
                    for (let i = 0; i < 24; i++) {
                        const tVal = Number(temps[i]);
                        const cVal = Number(codes[i]);
                        const wVal = winds ? Number(winds[i]) : 8;
                        nextHours.push({
                            "temp": Number.isFinite(tVal) ? tVal : 12,
                            "code": Number.isFinite(cVal) ? Math.round(cVal) : 0,
                            "wind": Number.isFinite(wVal) ? wVal : 8
                        });
                    }
                    const sr = (Array.isArray(rises) && rises.length > 0) ? root.parseIsoHour(rises[0], 6.5) : 6.5;
                    let ss = (Array.isArray(sets) && sets.length > 0) ? root.parseIsoHour(sets[0], 18.2) : 18.2;
                    if (ss <= sr)
                        ss = 18.2;
                    const off = Number(data.utc_offset_seconds);

                    const cur = data.current;
                    const curHourDec = (cur && typeof cur.time === "string") ? root.parseIsoHour(cur.time, -1) : -1;
                    if (curHourDec >= 0) {
                        const parsedHour = Math.max(0, Math.min(23, Math.floor(curHourDec)));
                        root.currentAnchorMinutes = curHourDec * 60.0;
                        root.currentAnchorEpochMs = Date.now();
                        root.liveHour = parsedHour;
                    } else {
                        root.currentAnchorMinutes = -1;
                        root.currentAnchorEpochMs = 0;
                        root.liveHour = (new Date()).getHours();
                    }

                    if (cur && Number.isFinite(Number(cur.temperature_2m)) && Number.isFinite(Number(cur.weather_code))) {
                        root.liveCurrentTemp = Number(cur.temperature_2m);
                        root.liveCurrentCode = Math.round(Number(cur.weather_code));
                        root.liveCurrentIsDay = Number(cur.is_day) === 0 ? 0 : 1;
                        root.liveCurrentWind = Number.isFinite(Number(cur.wind_speed_10m)) ? Number(cur.wind_speed_10m) : 8;
                        root.hasLiveCurrent = true;
                        nextHours[root.liveHour] = {
                            "temp": root.liveCurrentTemp,
                            "code": root.liveCurrentCode,
                            "wind": root.liveCurrentWind
                        };
                    } else {
                        root.hasLiveCurrent = false;
                    }

                    root.forecastHours = nextHours;
                    root.forecastDateStr = (Array.isArray(data.daily.time) && data.daily.time.length > 0)
                        ? String(data.daily.time[0])
                        : "";
                    root.sunriseHour = sr;
                    root.sunsetHour = ss;
                    root.utcOffsetSeconds = Number.isFinite(off) ? Math.round(off) : 0;
                    root.hasLiveData = true;
                    root.isOffline = false;
                    root.fetchedLat = reqLat;
                    root.fetchedLon = reqLon;
                    root.forecastVersion += 1;
                    if (!root.isPreviewing)
                        root.setTargetHour(root.liveHour, false);
                    console.log(
                        "pixel-weather: forecast loaded",
                        root.cityName,
                        "liveHour=" + root.liveHour,
                        "currentTime=" + (cur && cur.time ? cur.time : "n/a")
                    );
                    root.requestAllRepaints();
                    return;
                } catch (err) {
                    console.warn("pixel-weather: forecast parse error:", err);
                }
            }

            root.isOffline = true;
            if (!root.hasLiveData || Math.abs(root.fetchedLat - reqLat) > 0.01 || Math.abs(root.fetchedLon - reqLon) > 0.01) {
                root.hasLiveData = false;
                root.applyFallbackData();
            }
        };

        xhr.onerror = function() {
            if (root.activeXhr !== xhr)
                return;
            root.activeXhr = null;
            root.isFetching = false;
            root.isOffline = true;
            if (!root.hasLiveData || Math.abs(root.fetchedLat - reqLat) > 0.01 || Math.abs(root.fetchedLon - reqLon) > 0.01) {
                root.hasLiveData = false;
                root.applyFallbackData();
            }
        };

        try {
            xhr.open("GET", url);
            xhr.send();
        } catch (err) {
            root.activeXhr = null;
            root.isFetching = false;
            root.isOffline = true;
        }
    }

    function applyAutoSceneIfEnabled() {
        if (!root.autoScene)
            return;
        const matched = Engine.sceneForCity(root.cityName);
        if (matched !== root.sceneKind) {
            root.sceneKind = matched;
            if (root.engineState)
                Engine.setScene(root.engineState, matched);
            root.persistData({ "scene": matched });
            sceneCanvas.requestPaint();
        }
    }

    function selectScene(kind) {
        root.playTick();
        const next = Engine.normalizeScene(kind);
        root.autoScene = false;
        root.sceneKind = next;
        root.scenePickerOpen = false;
        if (root.engineState)
            Engine.setScene(root.engineState, next);
        root.persistData({ "scene": next, "autoScene": false });
        sceneCanvas.requestPaint();
    }

    function toggleAutoScene() {
        root.playTick();
        const nextAuto = !root.autoScene;
        root.autoScene = nextAuto;
        if (nextAuto) {
            const matched = Engine.sceneForCity(root.cityName);
            root.sceneKind = matched;
            if (root.engineState)
                Engine.setScene(root.engineState, matched);
            root.persistData({ "autoScene": true, "scene": matched });
            sceneCanvas.requestPaint();
        } else {
            root.persistData({ "autoScene": false });
        }
    }

    function toggleScene(step) {
        root.selectScene(Engine.nextScene(root.sceneKind, step));
    }

    function toggleUnits() {
        root.playTick();
        const next = !root.useFahrenheit;
        root.useFahrenheit = next;
        root.persistData({ "useFahrenheit": next });
    }

    function toggleClockFormat() {
        root.playTick();
        const next = !root.use24Hour;
        root.use24Hour = next;
        root.persistData({ "use24Hour": next });
    }

    function selectAutoLocation() {
        root.playTick();
        root.autoLocation = true;
        root.cityPickerOpen = false;
        root.isPinnedPreview = false;
        root.hoverScrubbing = false;
        root.resolveAutoLocation(true);
    }

    function selectCity(entry) {
        if (!entry)
            return;
        root.playTick();
        root.autoLocation = false;
        root.cityName = String(entry.city);
        root.latitude = Number(entry.latitude);
        root.longitude = Number(entry.longitude);
        root.hasValidCoords = true;
        root.cityPickerOpen = false;
        root.isPinnedPreview = false;
        root.hoverScrubbing = false;
        root.persistData({
            "autoLocation": false,
            "city": root.cityName,
            "latitude": root.latitude,
            "longitude": root.longitude
        });
        root.applyAutoSceneIfEnabled();
        root.fetchForecast();
    }

    function scrubAt(localX, trackWidth, pin) {
        if (trackWidth <= 0)
            return;
        const ratio = Math.max(0, Math.min(0.9999, localX / trackWidth));
        const idx = Math.floor(ratio * 24);
        if (pin)
            root.isPinnedPreview = true;
        root.setTargetHour(idx, false);
    }

    onCurrentTempDigitsChanged: {
        Qt.callLater(() => {
            if (!root)
                return;
            if (root.displayTempDigits === "" || root.ecoMax || root.desktopCovered || !root.initialized) {
                tempRollAnim.stop();
                root.prevTempDigits = "";
                root.displayTempDigits = root.currentTempDigits;
                root.tempRollProgress = 1.0;
                return;
            }
            if (root.currentTempDigits === root.displayTempDigits)
                return;
            root.prevTempDigits = root.displayTempDigits;
            root.displayTempDigits = root.currentTempDigits;
            tempRollAnim.restart();
        });
    }

    onDesktopCoveredChanged: {
        if (root.desktopCovered) {
            if (Math.abs(root.targetHour - root.shownHour) >= 0.015) {
                root.shownHour = root.targetHour;
                root.lastEaseEpochMs = 0;
            }
        } else {
            root.updateLiveHourFromClock();
        }
    }

    onEcoMaxChanged: {
        if (root.ecoMax && Math.abs(root.targetHour - root.shownHour) >= 0.015) {
            root.shownHour = root.targetHour;
            root.lastEaseEpochMs = 0;
        }
    }

    onPluginApiChanged: {
        if (root.pluginApi && root.initialized) {
            root.startInitialLoad();
        } else {
            root.syncFromWidgetData();
        }
    }
    onEditModeChanged: {
        if (root.editMode) {
            root.cityPickerOpen = false;
            root.scenePickerOpen = false;
        }
    }

    Connections {
        target: root.pluginApi
        function onWidgetDataChanged() {
            root.syncFromWidgetData();
        }
    }

    Component.onCompleted: {
        root.syncFromWidgetData();
        root.engineState = Engine.createState(root.sceneKind);
        root.applyFallbackData();
        root.displayTempDigits = root.currentTempDigits;
        root.tempRollProgress = 1.0;
        root.initialized = true;
        root.requestAllRepaints();
        if (root.pluginApi)
            root.startInitialLoad();
        else
            bootTimer.restart();
    }

    Component.onDestruction: {
        root.abortPendingRequest();
    }

    // Brief fallback wait so pluginApi.widgetData arrives before deciding auto-detect vs saved city.
    Timer {
        id: bootTimer

        interval: 150
        repeat: false
        onTriggered: root.startInitialLoad()
    }

    // Adaptive stepped animation (125ms rain/snow, 180ms calm), strictly paused when Eco Max or desktop is covered.
    Timer {
        id: animTimer

        interval: root.isWetWeather ? 125 : 180
        repeat: true
        running: root.visible && !root.ecoMax && !root.desktopCovered && !root.cityPickerOpen && !root.scenePickerOpen
        onTriggered: {
            root.animClock += interval / 1000.0;
            sceneCanvas.requestPaint();
        }
    }

    // Smooth fractional hour easing for Bayer dot-by-dot cross-fades while scrubbing.
    Timer {
        id: scrubEaseTimer

        interval: 50
        repeat: true
        running: root.visible && !root.ecoMax && !root.desktopCovered && Math.abs(root.targetHour - root.shownHour) >= 0.015
        onTriggered: {
            const nowMs = Date.now();
            const dt = root.lastEaseEpochMs > 0
                ? Math.min(0.05, Math.max(0.005, (nowMs - root.lastEaseEpochMs) / 1000.0))
                : 0.05;
            root.lastEaseEpochMs = nowMs;
            const next = root.shownHour + (root.targetHour - root.shownHour) * (1 - Math.exp(-dt * 8));
            if (Math.abs(root.targetHour - next) < 0.015) {
                root.shownHour = root.targetHour;
                root.lastEaseEpochMs = 0;
            } else {
                root.shownHour = next;
            }
            root.requestAllRepaints();
        }
    }

    NumberAnimation {
        id: tempRollAnim

        target: root
        property: "tempRollProgress"
        from: 0.0
        to: 1.0
        duration: 240
        easing.type: Easing.OutCubic
    }

    // Refresh Open-Meteo forecast every 30 minutes.
    Timer {
        id: refreshTimer

        interval: 1800000
        repeat: true
        running: true
        onTriggered: {
            if (root.hasValidCoords)
                root.fetchForecast();
            else if (root.autoLocation)
                root.resolveAutoLocation(true);
        }
    }

    // Keep city-local current hour updated once per minute while visible.
    Timer {
        id: clockTimer

        interval: 60000
        repeat: true
        running: !root.desktopCovered
        onTriggered: root.updateLiveHourFromClock()
    }

    // Hard-offset Neo-Cartoon shadow strictly inside declared 296x298 bounds.
    Rectangle {
        x: 4
        y: 4
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.colShadow
    }

    // Full-bleed Neo-Cartoon card chassis seamlessly continuing the foreground silhouette.
    Rectangle {
        id: chassis

        x: 0
        y: 0
        width: Math.max(0, parent.width - 4)
        height: Math.max(0, parent.height - 4)
        radius: 0
        color: root.scenePanelColor
        border.width: 2
        border.color: root.isPreviewing ? root.colAccent : root.colOutline
        clip: true

        HoverHandler {
            id: cardHover
        }

        // Full-bleed 144x112 pixel-art Canvas scaled crisply 2x -> 288x224.
        Canvas {
            id: sceneCanvas

            property bool loggedFirstPaint: false

            x: 2
            y: 2
            width: Engine.PW
            height: Engine.PH
            transformOrigin: Item.TopLeft
            scale: 2
            smooth: false
            antialiasing: false
            renderTarget: Canvas.Image
            renderStrategy: Canvas.Immediate

            onAvailableChanged: {
                if (available) {
                    if (root.engineState)
                        root.engineState._prevBuf = null;
                    requestPaint();
                }
            }

            onPaint: {
                try {
                    if (!root.engineState)
                        return;
                    const ctx = getContext("2d");
                    if (!ctx)
                        return;
                    Engine.renderFrame(
                        root.engineState,
                        root.forecastHours,
                        root.shownHour,
                        root.sunriseHour,
                        root.sunsetHour,
                        root.animClock,
                        root.activeWind
                    );
                    const stats = Engine.paintCanvasRLE(root.engineState, ctx);
                    if (!sceneCanvas.loggedFirstPaint) {
                        sceneCanvas.loggedFirstPaint = true;
                        console.log(
                            "pixel-weather: first frame painted",
                            Engine.PW + "x" + Engine.PH,
                            "scene=" + root.sceneKind,
                            "colors=" + stats.colors,
                            "runs=" + stats.runs
                        );
                    }
                } catch (err) {
                    console.warn("pixel-weather onPaint error:", err);
                }
            }
        }

        // Upper-left sky HUD overlay (city + weather condition + minimal status pill if needed)
        Column {
            x: 14
            y: 12
            width: 158
            spacing: 2
            z: 5
            visible: !root.cityPickerOpen && !root.scenePickerOpen

            Item {
                width: parent.width
                height: cityHudText.implicitHeight

                Text {
                    x: 1
                    y: 1
                    width: parent.width
                    text: root.cityName
                    font.family: root.fontBody
                    font.pixelSize: 13
                    font.bold: true
                    color: root.scenePanelColor
                    elide: Text.ElideRight
                }

                Text {
                    id: cityHudText

                    width: parent.width
                    text: root.cityName
                    font.family: root.fontBody
                    font.pixelSize: 13
                    font.bold: true
                    color: root.sceneTextColor
                    elide: Text.ElideRight
                }
            }

            Item {
                width: parent.width
                height: condHudText.implicitHeight

                Text {
                    x: 1
                    y: 1
                    width: parent.width
                    text: root.activeDesc
                    font.family: root.fontBody
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: root.scenePanelColor
                    elide: Text.ElideRight
                }

                Text {
                    id: condHudText

                    width: parent.width
                    text: root.activeDesc
                    font.family: root.fontBody
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    color: root.sceneTextColor
                    elide: Text.ElideRight
                }
            }

            Row {
                spacing: 4
                visible: root.isOffline || root.ecoMax

                Rectangle {
                    visible: root.isOffline
                    implicitWidth: offLbl.implicitWidth + 6
                    implicitHeight: 13
                    radius: 0
                    color: root.colSurface0
                    border.width: 1
                    border.color: root.colDanger

                    Text {
                        id: offLbl

                        anchors.centerIn: parent
                        text: "OFFLINE"
                        font.family: root.fontDisplay
                        font.pixelSize: 7
                        font.bold: true
                        color: root.colDanger
                    }
                }

                Rectangle {
                    visible: root.ecoMax
                    implicitWidth: ecoLbl.implicitWidth + 6
                    implicitHeight: 13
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
            }
        }

        // Upper-right sky HUD overlay (rolling temperature digits + stationary degree symbol)
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 4
            z: 5
            spacing: 0
            visible: !root.cityPickerOpen && !root.scenePickerOpen

            TextMetrics {
                id: tempOutMetrics

                font.family: root.fontDisplay
                font.pixelSize: 40
                font.bold: true
                text: root.tempRollProgress < 0.999 ? root.prevTempDigits : ""
            }

            TextMetrics {
                id: tempInMetrics

                font.family: root.fontDisplay
                font.pixelSize: 40
                font.bold: true
                text: root.displayTempDigits
            }

            Item {
                width: Math.ceil(Math.max(tempOutMetrics.width, tempInMetrics.width)) + 4
                height: 48
                clip: true

                Item {
                    visible: root.tempRollProgress < 0.999 && root.prevTempDigits !== ""
                    width: parent.width
                    height: parent.height
                    y: Math.round(-root.tempRollProgress * 42)
                    opacity: Math.max(0, 1.0 - root.tempRollProgress)

                    Text {
                        x: Math.round(parent.width - width)
                        y: 2
                        text: root.prevTempDigits
                        font.family: root.fontDisplay
                        font.pixelSize: 40
                        font.bold: true
                        color: root.scenePanelColor
                    }

                    Text {
                        id: tempOutMain

                        x: Math.round(parent.width - width - 2)
                        y: 0
                        text: root.prevTempDigits
                        font.family: root.fontDisplay
                        font.pixelSize: 40
                        font.bold: true
                        color: root.sceneTextColor
                    }
                }

                Item {
                    width: parent.width
                    height: parent.height
                    y: (root.tempRollProgress < 0.999 && root.prevTempDigits !== "")
                        ? Math.round((1.0 - root.tempRollProgress) * 42)
                        : 0
                    opacity: (root.tempRollProgress < 0.999 && root.prevTempDigits !== "")
                        ? Math.min(1.0, root.tempRollProgress * 1.15)
                        : 1.0

                    Text {
                        x: Math.round(parent.width - width)
                        y: 2
                        text: tempInMetrics.text
                        font.family: root.fontDisplay
                        font.pixelSize: 40
                        font.bold: true
                        color: root.scenePanelColor
                    }

                    Text {
                        id: tempInMain

                        x: Math.round(parent.width - width - 2)
                        y: 0
                        text: tempInMetrics.text
                        font.family: root.fontDisplay
                        font.pixelSize: 40
                        font.bold: true
                        color: root.sceneTextColor
                    }
                }
            }

            Item {
                width: degHudMain.implicitWidth + 2
                height: 48

                Text {
                    x: 2
                    y: 2
                    text: "°"
                    font.family: root.fontDisplay
                    font.pixelSize: 40
                    font.bold: true
                    color: root.scenePanelColor
                }

                Text {
                    id: degHudMain

                    x: 0
                    y: 0
                    text: "°"
                    font.family: root.fontDisplay
                    font.pixelSize: 40
                    font.bold: true
                    color: root.sceneTextColor
                }
            }
        }

        // Hover-only compact corner pills (scene, city, unit) + persistent NOW reset while previewing
        RowLayout {
            x: 10
            y: 196
            width: 272
            height: 20
            spacing: 4
            z: 8

            Row {
                id: hoverPills

                spacing: 4
                opacity: ((cardHover.hovered || root.cityPickerOpen || root.scenePickerOpen) && !root.editMode) ? 1.0 : 0.0
                visible: opacity > 0.01

                Behavior on opacity {
                    enabled: !root.ecoMax
                    NumberAnimation { duration: 120 }
                }

                // Scene picker pill (left-click opens picker popover, right-click quick-cycles)
                Rectangle {
                    implicitWidth: Math.min(88, scenePillLbl.implicitWidth + 10)
                    implicitHeight: 19
                    radius: 0
                    color: root.scenePickerOpen
                        ? root.colAccent
                        : (scenePillMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0)
                    border.width: 1
                    border.color: root.scenePickerOpen || scenePillMouse.containsMouse ? root.colAccent : root.colOutline

                    Text {
                        id: scenePillLbl

                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, parent.width - 8)
                        text: (root.autoScene ? "◎ " : "") + Engine.sceneLabel(root.sceneKind) + " ▾"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.scenePickerOpen ? root.colSurface0 : root.colAccent
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: scenePillMouse

                        anchors.fill: parent
                        enabled: !root.editMode && hoverPills.opacity > 0.1
                        hoverEnabled: enabled
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: (mouse) => {
                            if (mouse.button === Qt.RightButton) {
                                root.toggleScene(1);
                            } else {
                                root.playTick();
                                root.cityPickerOpen = false;
                                root.scenePickerOpen = !root.scenePickerOpen;
                            }
                        }
                    }
                }

                // City picker pill
                Rectangle {
                    implicitWidth: Math.min(96, cityPillLbl.implicitWidth + 10)
                    implicitHeight: 19
                    radius: 0
                    color: root.cityPickerOpen
                        ? root.colAccent
                        : (cityPillMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0)
                    border.width: 1
                    border.color: root.cityPickerOpen || cityPillMouse.containsMouse ? root.colAccent : root.colOutline

                    Text {
                        id: cityPillLbl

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
                        id: cityPillMouse

                        anchors.fill: parent
                        enabled: !root.editMode && hoverPills.opacity > 0.1
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            root.playTick();
                            root.scenePickerOpen = false;
                            root.cityPickerOpen = !root.cityPickerOpen;
                        }
                    }
                }

                // Unit toggle pill
                Rectangle {
                    implicitWidth: unitPillLbl.implicitWidth + 10
                    implicitHeight: 19
                    radius: 0
                    color: unitPillMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: unitPillMouse.containsMouse ? root.colAccent : root.colOutline

                    Text {
                        id: unitPillLbl

                        anchors.centerIn: parent
                        text: root.useFahrenheit ? "°F" : "°C"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.colText
                    }

                    MouseArea {
                        id: unitPillMouse

                        anchors.fill: parent
                        enabled: !root.editMode && hoverPills.opacity > 0.1
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.toggleUnits()
                    }
                }

                // 12h / 24h clock format pill
                Rectangle {
                    implicitWidth: clockPillLbl.implicitWidth + 10
                    implicitHeight: 19
                    radius: 0
                    color: clockPillMouse.containsMouse ? root.colSurfaceAccent : root.colSurface0
                    border.width: 1
                    border.color: clockPillMouse.containsMouse ? root.colAccent : root.colOutline

                    Text {
                        id: clockPillLbl

                        anchors.centerIn: parent
                        text: root.use24Hour ? "24H" : "12H"
                        font.family: root.fontDisplay
                        font.pixelSize: 8
                        font.bold: true
                        color: root.colText
                    }

                    MouseArea {
                        id: clockPillMouse

                        anchors.fill: parent
                        enabled: !root.editMode && hoverPills.opacity > 0.1
                        hoverEnabled: enabled
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.toggleClockFormat()
                    }
                }
            }

            Item { Layout.fillWidth: true }

            // Return-to-live-hour chip whenever user clicked/pinned a preview hour
            Rectangle {
                visible: root.isPinnedPreview && !root.editMode && !root.cityPickerOpen && !root.scenePickerOpen
                implicitWidth: resetNowLbl.implicitWidth + 10
                implicitHeight: 19
                radius: 0
                color: resetNowMouse.containsMouse ? root.colAccent : root.colSurface0
                border.width: 1
                border.color: root.colAccent

                Text {
                    id: resetNowLbl

                    anchors.centerIn: parent
                    text: "NOW ↺"
                    font.family: root.fontDisplay
                    font.pixelSize: 8
                    font.bold: true
                    color: resetNowMouse.containsMouse ? root.colSurface0 : root.colText
                }

                MouseArea {
                    id: resetNowMouse

                    anchors.fill: parent
                    enabled: !root.editMode && root.isPinnedPreview && !root.cityPickerOpen && !root.scenePickerOpen
                    hoverEnabled: enabled
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        root.playTick();
                        root.isPinnedPreview = false;
                        root.hoverScrubbing = false;
                        root.updateLiveHourFromClock();
                        root.setTargetHour(root.liveHour, false);
                    }
                }
            }
        }

        // Seamless OG 24-hour forecast strip directly on the foreground silhouette color.
        Item {
            id: forecastStrip

            x: 2
            y: 226
            width: 288
            height: 64
            z: 4

            // Floating active hour label + upstream exact pixel weather icon perched over active bar dip
            Column {
                id: activeMarker

                readonly property real barStep: barsArea.width / 24
                readonly property real targetX: barsArea.x + (root.shownHour + 0.5) * barStep - (width / 2)

                x: Math.max(8, Math.min(forecastStrip.width - width - 8, Math.round(targetX)))
                y: 0
                spacing: 2
                z: 3

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Engine.formatClock(root.activeHour, root.use24Hour, false)
                    font.family: root.fontBody
                    font.pixelSize: 9
                    font.bold: true
                    color: root.sceneTextColor
                }

                Item {
                    width: 18
                    height: 18
                    anchors.horizontalCenter: parent.horizontalCenter

                    Canvas {
                        id: weatherIconCanvas

                        anchors.centerIn: parent
                        width: 24
                        height: 24
                        scale: 0.75
                        smooth: false
                        antialiasing: false
                        renderTarget: Canvas.Image
                        renderStrategy: Canvas.Immediate

                        Connections {
                            target: root
                            function onActiveCodeChanged() { weatherIconCanvas.requestPaint(); }
                            function onActiveHourChanged() { weatherIconCanvas.requestPaint(); }
                            function onSceneTextColorChanged() { weatherIconCanvas.requestPaint(); }
                            function onColAccentAltChanged() { weatherIconCanvas.requestPaint(); }
                        }

                        onAvailableChanged: {
                            if (available)
                                requestPaint();
                        }

                        onPaint: {
                            try {
                                const ctx = getContext("2d");
                                if (!ctx)
                                    return;
                                Engine.paintWeatherIcon(
                                    ctx,
                                    width,
                                    height,
                                    root.activeCode,
                                    root.activeHour,
                                    root.sunriseHour,
                                    root.sunsetHour,
                                    root.sceneTextColor.toString(),
                                    root.colAccentAlt.toString()
                                );
                            } catch (err) {
                                console.warn("pixel-weather icon onPaint error:", err);
                            }
                        }
                    }
                }
            }

            // 24 vertical pixel temperature bars with checkerboard wet hours & smooth dip
            Item {
                id: barsArea

                x: 12
                y: 26
                width: 264
                height: 24

                Canvas {
                    id: barsCanvas

                    anchors.fill: parent
                    antialiasing: false
                    renderTarget: Canvas.Image
                    renderStrategy: Canvas.Immediate

                    Connections {
                        target: root
                        function onForecastVersionChanged() { barsCanvas.requestPaint(); }
                        function onScenePastColorChanged() { barsCanvas.requestPaint(); }
                        function onSceneFutureColorChanged() { barsCanvas.requestPaint(); }
                        function onIsPinnedPreviewChanged() { barsCanvas.requestPaint(); }
                    }

                    onAvailableChanged: {
                        if (available)
                            requestPaint();
                    }

                    onPaint: {
                        try {
                            const ctx = getContext("2d");
                            if (!ctx)
                                return;
                            Engine.paintForecastBars(
                                ctx,
                                width,
                                height,
                                root.forecastHours,
                                root.shownHour,
                                root.sunriseHour,
                                root.sunsetHour,
                                root.scenePastColor.toString(),
                                (root.isPinnedPreview ? root.colAccent : root.sceneFutureColor).toString()
                            );
                        } catch (err) {
                            console.warn("pixel-weather bars onPaint error:", err);
                        }
                    }
                }
            }

            // Bottom hour ticks aligned with the 24 bars (12h / 24h)
            Item {
                x: barsArea.x
                y: 52
                width: barsArea.width
                height: 11

                Text {
                    x: 0
                    text: Engine.formatClock(0, root.use24Hour, false)
                    font.family: root.fontBody
                    font.pixelSize: 8
                    color: root.scenePastColor
                }

                Text {
                    x: Math.round(parent.width * 0.25) - (width / 2)
                    text: Engine.formatClock(6, root.use24Hour, false)
                    font.family: root.fontBody
                    font.pixelSize: 8
                    color: root.scenePastColor
                }

                Text {
                    x: Math.round(parent.width * 0.5) - (width / 2)
                    text: Engine.formatClock(12, root.use24Hour, false)
                    font.family: root.fontBody
                    font.pixelSize: 8
                    color: root.scenePastColor
                }

                Text {
                    x: Math.round(parent.width * 0.75) - (width / 2)
                    text: Engine.formatClock(18, root.use24Hour, false)
                    font.family: root.fontBody
                    font.pixelSize: 8
                    color: root.scenePastColor
                }
            }

            // Full-strip hover, click & drag scrubber (disabled during editMode)
            MouseArea {
                anchors.fill: parent
                enabled: !root.editMode && !root.cityPickerOpen && !root.scenePickerOpen
                hoverEnabled: enabled
                cursorShape: enabled ? Qt.SizeHorCursor : Qt.ArrowCursor
                onPressed: (mouse) => {
                    root.playTick();
                    root.hoverScrubbing = false;
                    root.scrubAt(mouse.x - barsArea.x, barsArea.width, true);
                }
                onPositionChanged: (mouse) => {
                    if (pressed) {
                        root.hoverScrubbing = false;
                        root.scrubAt(mouse.x - barsArea.x, barsArea.width, true);
                    } else if (containsMouse) {
                        root.hoverScrubbing = true;
                        root.scrubAt(mouse.x - barsArea.x, barsArea.width, false);
                    }
                }
                onClicked: (mouse) => {
                    root.hoverScrubbing = false;
                    root.scrubAt(mouse.x - barsArea.x, barsArea.width, true);
                }
                onExited: {
                    root.hoverScrubbing = false;
                    if (!root.isPinnedPreview)
                        root.setTargetHour(root.liveHour, false);
                }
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
                        text: "SELECT CITY"
                        font.family: root.fontDisplay
                        font.pixelSize: 10
                        font.bold: true
                        color: root.colAccent
                    }

                    Item { Layout.fillWidth: true }

                    Rectangle {
                        implicitWidth: refreshLbl.implicitWidth + 10
                        implicitHeight: 20
                        radius: 0
                        color: refreshMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2
                        border.width: 1
                        border.color: refreshMouse.containsMouse ? root.colAccent : root.colOutline

                        Text {
                            id: refreshLbl

                            anchors.centerIn: parent
                            text: "↻ SYNC"
                            font.family: root.fontDisplay
                            font.pixelSize: 8
                            font.bold: true
                            color: root.colText
                        }

                        MouseArea {
                            id: refreshMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playTick();
                                root.cityPickerOpen = false;
                                if (root.autoLocation && !root.hasValidCoords)
                                    root.resolveAutoLocation(true);
                                else
                                    root.fetchForecast();
                            }
                        }
                    }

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
                                onClicked: {
                                    if (cityChoice.isAutoEntry)
                                        root.selectAutoLocation();
                                    else
                                        root.selectCity(cityChoice.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Mouse-only in-card Scene Picker Overlay
        Rectangle {
            anchors.fill: parent
            anchors.margins: 2
            visible: root.scenePickerOpen && !root.editMode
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
                        text: "SELECT SCENE"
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
                        color: sceneCloseMouse.containsMouse ? root.colDanger : root.colSurface2
                        border.width: 1
                        border.color: sceneCloseMouse.containsMouse ? root.colOutlineContrast : root.colOutline

                        Text {
                            anchors.centerIn: parent
                            text: "×"
                            font.family: root.fontDisplay
                            font.pixelSize: 11
                            font.bold: true
                            color: sceneCloseMouse.containsMouse ? root.colSurface0 : root.colText
                        }

                        MouseArea {
                            id: sceneCloseMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.playTick();
                                root.scenePickerOpen = false;
                            }
                        }
                    }
                }

                // Balanced 2x4 Scene grid (Auto Match City + 7 procedural scenes)
                GridLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    columns: 2
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.scenePickerEntries

                        delegate: Rectangle {
                            id: sceneChoice

                            required property var modelData
                            readonly property bool isAutoEntry: Boolean(modelData.isAuto)
                            readonly property bool selected: sceneChoice.isAutoEntry
                                ? root.autoScene
                                : (root.sceneKind === String(modelData.kind))
                            readonly property bool selectedSolid: sceneChoice.isAutoEntry
                                ? root.autoScene
                                : (sceneChoice.selected && !root.autoScene)

                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            radius: 0
                            color: sceneChoice.selectedSolid
                                ? root.colAccent
                                : (sceneChoice.selected || sceneChoiceMouse.containsMouse ? root.colSurfaceAccent : root.colSurface2)
                            border.width: 2
                            border.color: sceneChoice.selectedSolid
                                ? root.colOutlineContrast
                                : (sceneChoice.selected || sceneChoiceMouse.containsMouse ? root.colAccent : root.colOutline)

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                text: sceneChoice.isAutoEntry
                                    ? "◎ AUTO (CITY)"
                                    : Engine.sceneLabel(String(sceneChoice.modelData.kind))
                                font.family: root.fontDisplay
                                font.pixelSize: 8
                                font.bold: true
                                color: sceneChoice.selectedSolid ? root.colSurface0 : root.colText
                                elide: Text.ElideRight
                            }

                            MouseArea {
                                id: sceneChoiceMouse

                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (sceneChoice.isAutoEntry)
                                        root.toggleAutoScene();
                                    else
                                        root.selectScene(String(sceneChoice.modelData.kind));
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
