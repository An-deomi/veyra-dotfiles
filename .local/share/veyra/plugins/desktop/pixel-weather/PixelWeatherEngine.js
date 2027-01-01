.pragma library

// Procedural pixel-art weather scene engine ported from ravenZ3/pixel-weather
// (https://github.com/ravenZ3/pixel-weather, MIT License).
// Copyright (c) 2026 Ramjan Khandelwal.

// Output pixel-art resolution (exact 2x nearest-neighbor scale -> 288x224).
var PW = 144;
var PH = 112;
var PIXELS = PW * PH;

// Original layout coordinate system from pixel-weather.c.
var LW = 230;
var LH = 181;
var SKY = 125;
var SHORE = 158;
var SEA = 122;

var SX = PW / LW;
var SY = PH / LH;
var SKY_PX = Math.floor(SKY * SY);
var SHORE_PX = Math.floor(SHORE * SY);
var SEA_PX = Math.floor(SEA * SY);

// Lighting / weather scene indices.
var DAWN = 0;
var MORNING = 1;
var NOON = 2;
var GOLDEN = 3;
var DUSK = 4;
var NIGHT = 5;
var STORM = 6;
var RAIN = 7;
var GRAY = 8;
var FOG = 9;
var SNOW = 10;
var SCENES = 11;

// Selectable weather backdrop scenes.
var SCENE_ORDER = ["coast", "castle", "forest", "damascus", "house", "kyoto", "observatory"];
var SCENE_LABELS = {
    coast: "COAST",
    castle: "CASTLE",
    forest: "FOREST",
    damascus: "DAMASCUS",
    house: "OLD HOUSE",
    kyoto: "KYOTO",
    observatory: "OBSERVATORY"
};

function normalizeScene(kind) {
    var k = String(kind || "").toLowerCase().trim();
    return SCENE_ORDER.indexOf(k) !== -1 ? k : "coast";
}

function nextScene(kind, step) {
    var cur = SCENE_ORDER.indexOf(normalizeScene(kind));
    var delta = step === undefined ? 1 : (step | 0);
    var n = SCENE_ORDER.length;
    return SCENE_ORDER[((cur + delta) % n + n) % n];
}

function sceneLabel(kind) {
    return SCENE_LABELS[normalizeScene(kind)] || "COAST";
}

function sceneForCity(cityName) {
    var c = String(cityName || "").toLowerCase().trim();
    if (/(^|\b)(tromso|fairbanks|yellowknife|anchorage|rovaniemi|abisko|lapland|flagstaff|greenwich|atacama)(\b|$)/.test(c))
        return "observatory";
    if (/tokyo|kyoto|osaka|nara|sapporo|fukuoka|yokohama|hiroshima|nagoya|sendai|japan/.test(c))
        return "kyoto";
    if (/damascus|dimashq|sham|syria/.test(c))
        return "damascus";
    if (/aleppo|homs|hama|amman|beirut|cairo|fez|marrakech|tunis|jerusalem|baghdad|isfahan|petra|palmyra/.test(c))
        return "house";
    if (/seattle|portland|vancouver|zurich|geneva|innsbruck|salzburg|oslo|stockholm|helsinki|denver|aspen|munich|bern|banff/.test(c))
        return "forest";
    if (/(^|\b)(edinburgh|london|prague|vienna|heidelberg|budapest|krakow|dublin|paris|rome|florence|oxford)(\b|$)|^york$/.test(c))
        return "castle";
    return "coast";
}

// Materials.
var AIR = 0;
var STONE = 1;
var ROOF = 2;
var ROCK = 3;
var GRASS = 4;
var WINDOW = 5;
var FAR = 6;
var HILL = 7;
var WOOD = 8;
var LAKE = 9;
var FRONT = 10;
var SAND = 11;

// Coarse grid step for overcast clouds and fog banks.
var LID = 3;
var LID_W = Math.floor(PW / LID) + 2;
var LID_H = Math.floor(PH / LID) + 2;

var BAYER4 = [
    [0, 8, 2, 10],
    [12, 4, 14, 6],
    [3, 11, 1, 9],
    [15, 7, 13, 5]
];

var COLORS_BASE = [
    // DAWN
    { ink: [0x3d3a59, 0xd2566a, 0xf5a585, 0xfdf0d5], sky: [0xe88a8d, 0xee9694, 0xed9b95, 0xeea098, 0xf4ac9e, 0xf6b8a4, 0xf9c3a8, 0xfbceae], cloud: [0xe98d8e, 0xf7ab98] },
    // MORNING
    { ink: [0x244c4c, 0x4c9a83, 0xf0c48a, 0xfdf0d5], sky: [0x74b39c, 0x7cbaa2, 0x86bfa6, 0x96c5ab, 0xacccb0, 0xc6d8b7, 0xe2e2bf, 0xf1e9c7], cloud: [0xd3dcbb, 0xfaf0d2] },
    // NOON
    { ink: [0x133f61, 0x1f7dbb, 0x8accdf, 0xfdf3dc], sky: [0x1b78b8, 0x1f80be, 0x2a8cc6, 0x3f9ccf, 0x5db0d8, 0x82c6dd, 0xa5d6e4, 0xb8dfe8], cloud: [0xa4d5ea, 0xfbf8ee] },
    // GOLDEN
    { ink: [0x1a323a, 0x2f8579, 0xecb45f, 0xfdeec2], sky: [0x43918c, 0x47948e, 0x4f968c, 0x6b9c87, 0x91a482, 0xc8b77d, 0xe0bc7a, 0xe6c683], cloud: [0xdcb474, 0xfbdc97] },
    // DUSK
    { ink: [0x2b161d, 0xb5302a, 0xf0953c, 0xfde6a2], sky: [0xa83227, 0xb1382a, 0xb8402a, 0xc34d2d, 0xd56435, 0xe3773b, 0xee923f, 0xf5aa4c], cloud: [0xb8452e, 0xd9653a] },
    // NIGHT
    { ink: [0x0a1227, 0x24508c, 0x5b97cf, 0xfbeec4], sky: [0x07132c, 0x091835, 0x0b1c3d, 0x0f2348, 0x10264e, 0x142c55, 0x183361, 0x1c3a6b], cloud: [0x142a50, 0x24436f] },
    // STORM
    { ink: [0x121d29, 0x3a4f61, 0x8b9ba8, 0xf0ead8], sky: [0x17222f, 0x1f2d3b, 0x293a49, 0x344857, 0x415766, 0x4f6674, 0x5f7682, 0x71878f], cloud: [0, 0] },
    // RAIN
    { ink: [0x1b2f3c, 0x47697b, 0x9db6bf, 0xf3ecd9], sky: [0x3b515f, 0x465e6c, 0x526b7a, 0x5f7987, 0x6c8693, 0x7a939f, 0x89a0aa, 0x9aafb6], cloud: [0, 0] },
    // GRAY
    { ink: [0x22343f, 0x587d8c, 0xb1c6cc, 0xf7efdc], sky: [0x64798a, 0x71869a, 0x7f94a6, 0x8fa2b1, 0x9fb0bb, 0xafbdc4, 0xc0cacc, 0xd2d7d3], cloud: [0, 0] },
    // FOG
    { ink: [0x33464f, 0x6f8c96, 0xbccccf, 0xfaf4e4], sky: [0x95a6ab, 0x9dadb1, 0xa5b4b7, 0xadbbbd, 0xb5c2c2, 0xbec9c7, 0xc7d0cc, 0xd1d7d1], cloud: [0, 0] },
    // SNOW
    { ink: [0x243250, 0x5d7396, 0xb3c1d4, 0xffffff], sky: [0x6b86a5, 0x7892b0, 0x86a0bb, 0x95adc5, 0xa4bacd, 0xb3c6d6, 0xc3d2de, 0xd3dee6], cloud: [0, 0] }
];

var PAINTS_BASE = [
    // DAWN
    { stone: [0x5a3a5c, 0xc07c80, 0xffc49c], roof: [0x3f3258, 0x80507a, 0xcf7f8a], rock: [0x453456, 0x8f5c68, 0xdc9680], grass: [0x4b3d5a, 0x8d6670, 0xc99a7c], far: [0xb8788e, 0xd98f92, 0xf5ae98], wood: [0x6d5073, 0x8a5f7e, 0xa8708a], lake: [0x8a6284, 0xf7b9a2], glint: 0xffe3c8, lit: 0.2 },
    // MORNING
    { stone: [0x42564f, 0xb99c70, 0xfde2a8], roof: [0x20494c, 0x3f7f76, 0x8cb898], rock: [0x2c5058, 0x7c7660, 0xc9a878], grass: [0x31594c, 0x6f8a56, 0xb5bd70], far: [0x78b09a, 0x98c4a4, 0xc9dcae], wood: [0x2f6a5c, 0x458573, 0x68a488], lake: [0x3a7f74, 0xb9dcbc], glint: 0xfdf3d4, lit: 0.0 },
    // NOON
    { stone: [0x4b5666, 0xbd9d7a, 0xfde3b0], roof: [0x1c3a5c, 0x35699a, 0x7fabc8], rock: [0x2a4763, 0x80695f, 0xc9a07a], grass: [0x2d5660, 0x648a50, 0xaebb62], far: [0x3f92c6, 0x6bb2d2, 0xb0d6d8], wood: [0x1c5f92, 0x3078ac, 0x4794c0], lake: [0x1b639b, 0x86c6df], glint: 0xfffbe8, lit: 0.0 },
    // GOLDEN
    { stone: [0x4a3a34, 0xc08a4c, 0xffd883], roof: [0x20363f, 0x40686a, 0x90a282], rock: [0x2d3338, 0x80583a, 0xd3965a], grass: [0x30452f, 0x6f7a3c, 0xc0a94c], far: [0x7c9478, 0xa3a578, 0xdcb878], wood: [0x2a5a54, 0x457064, 0x68886a], lake: [0x2a625f, 0xc9a868], glint: 0xffe9a6, lit: 0.15 },
    // DUSK
    { stone: [0x31141f, 0x91402a, 0xec8238], roof: [0x28141f, 0x58232b, 0x9c4436], rock: [0x24111b, 0x5c2820, 0xb0562e], grass: [0x27141b, 0x5a2c1e, 0x9c5228], far: [0x98352c, 0xb84c2f, 0xe07238], wood: [0x4e1c26, 0x6c2529, 0x90312c], lake: [0x5a1f28, 0xe57834], glint: 0xffe08c, lit: 0.45 },
    // NIGHT
    { stone: [0x0c1730, 0x263b60, 0x5a7ba6], roof: [0x0a1530, 0x1d3a66, 0x44709f], rock: [0x0a1328, 0x1d2f4e, 0x42597c], grass: [0x0a1629, 0x1c3448, 0x34556a], far: [0x122a55, 0x1c3866, 0x2f5185], wood: [0x0b1c3c, 0x11284d, 0x183561], lake: [0x0c1d40, 0x274a7d], glint: 0xfbeec4, lit: 0.72 },
    // STORM
    { stone: [0x141f2b, 0x3c4c58, 0x7c8b90], roof: [0x101d2a, 0x263b4b, 0x4e6675], rock: [0x111c26, 0x2c3942, 0x5e6d72], grass: [0x14252b, 0x2b3f41, 0x4d625d], far: [0x283d4b, 0x364e5d, 0x496372], wood: [0x182a37, 0x213643, 0x2d4452], lake: [0x172b38, 0x5b7985], glint: 0xb5c8ca, lit: 0.5 },
    // RAIN
    { stone: [0x2a3946, 0x66757b, 0xafb6b0], roof: [0x20364a, 0x3f5f76, 0x7a99aa], rock: [0x25343f, 0x545c5a, 0x8f9488], grass: [0x263f3a, 0x4a6b4c, 0x7f9a68], far: [0x5b7584, 0x6e8896, 0x88a3ad], wood: [0x30495a, 0x3f5c6d, 0x547384], lake: [0x31505f, 0x8baab3], glint: 0xc0d0d0, lit: 0.28 },
    // GRAY
    { stone: [0x3c4a56, 0x8b9294, 0xd3d3c6], roof: [0x2c4559, 0x4f6f86, 0x8aa5b3], rock: [0x33434f, 0x6b7070, 0xa7a698], grass: [0x34504a, 0x5f7f5a, 0x9bae78], far: [0x7690a0, 0x8ba3b0, 0xa9bcc3], wood: [0x40596a, 0x546f80, 0x6d8897], lake: [0x48677a, 0xa9bfc7], glint: 0xcfdadb, lit: 0.08 },
    // FOG
    { stone: [0x56666c, 0x8f9d9e, 0xc6cdc6], roof: [0x4b6069, 0x6d848c, 0x9aadb1], rock: [0x52636a, 0x7a898a, 0xa6b0ab], grass: [0x546a66, 0x78908a, 0xa2b3a4], far: [0x9cadb1, 0xa9b8ba, 0xb8c4c3], wood: [0x73888f, 0x84989d, 0x96a8ab], lake: [0x7d939a, 0xb9c7c7], glint: 0xe0e4dd, lit: 0.25 },
    // SNOW
    { stone: [0x35456a, 0x7f8dab, 0xd3dae4], roof: [0x5f789e, 0xa9bcd2, 0xffffff], rock: [0x33405f, 0x8593b0, 0xf6fafd], grass: [0x8fa5c0, 0xc6d3e0, 0xffffff], far: [0x7f9abb, 0xa9bfd3, 0xe4ecf2], wood: [0x465f86, 0x7089aa, 0x9fb4ca], lake: [0x44648c, 0xb4c9d8], glint: 0xf0f6fa, lit: 0.3 }
];

// ---------- math & color helpers ----------
function clamp(v, lo, hi) {
    return v < lo ? lo : (v > hi ? hi : v);
}

function mix(a, b, t) {
    return a + (b - a) * t;
}

function smooth(t) {
    var c = clamp(t, 0, 1);
    return c * c * (3 - 2 * c);
}

function half(v) {
    return Math.floor(v * 2) / 2;
}

function fmodPos(a, b) {
    var r = a % b;
    return r < 0 ? r + b : r;
}

function hash(x, y) {
    var ix = x | 0;
    var iy = y | 0;
    var n = (Math.imul(ix, 374761393) + Math.imul(iy, 668265263)) >>> 0;
    n = Math.imul((n ^ (n >>> 13)) >>> 0, 1274126177) >>> 0;
    return ((n ^ (n >>> 16)) & 0xffff) / 65536.0;
}

function speck(x, y) {
    return hash(Math.floor(x * 2), Math.floor(y * 2)) - 0.5;
}

function noise(x, y) {
    var ix = Math.floor(x);
    var iy = Math.floor(y);
    var fx = smooth(x - ix);
    var fy = smooth(y - iy);
    return mix(
        mix(hash(ix, iy), hash(ix + 1, iy), fx),
        mix(hash(ix, iy + 1), hash(ix + 1, iy + 1), fx),
        fy
    );
}

function fbm(x, y) {
    return noise(x, y) * 0.55 + noise(x * 2.1, y * 2.1) * 0.3 + noise(x * 4.3, y * 4.3) * 0.15;
}

function bayer(x, y) {
    return (BAYER4[y & 3][x & 3] + 0.5) / 16.0;
}

function blend(a, b, t) {
    var k = clamp(t, 0, 1) * 256 | 0;
    var inv = 256 - k;
    var rb = ((((a & 0xff00ff) * inv) + ((b & 0xff00ff) * k)) >>> 8) & 0xff00ff;
    var g = ((((a & 0x00ff00) * inv) + ((b & 0x00ff00) * k)) >>> 8) & 0x00ff00;
    return (rb | g) >>> 0;
}

function dimColor(c) {
    var r = (((c >>> 16) & 255) * 0.27 + 4) | 0;
    var g = (((c >>> 8) & 255) * 0.36 + 7) | 0;
    var b = ((c & 255) * 0.52 + 16) | 0;
    return ((r << 16) | (g << 8) | b) >>> 0;
}

function timesColor(a, b) {
    var r = ((((a >>> 16) & 255) * ((b >>> 16) & 255)) / 255) | 0;
    var g = ((((a >>> 8) & 255) * ((b >>> 8) & 255)) / 255) | 0;
    var bl = (((a & 255) * (b & 255)) / 255) | 0;
    return ((r << 16) | (g << 8) | bl) >>> 0;
}

function greyColor(c, k) {
    var v = ((((c >>> 16) & 255) * 3 + ((c >>> 8) & 255) * 6 + (c & 255)) / 10) | 0;
    var target = (((v * 93 / 100) | 0) << 16) | (v << 8) | Math.min((v * 105 / 100) | 0, 255);
    return blend(c, target >>> 0, k);
}

var HEX_CACHE = Object.create(null);
var HEX_CACHE_COUNT = 0;

function hexString(c) {
    var s = (c & 0xffffff).toString(16);
    while (s.length < 6)
        s = "0" + s;
    return "#" + s;
}

function hexCached(c) {
    var k = c & 0xffffff;
    var s = HEX_CACHE[k];
    if (s !== undefined)
        return s;
    if (HEX_CACHE_COUNT > 4096) {
        HEX_CACHE = Object.create(null);
        HEX_CACHE_COUNT = 0;
    }
    s = hexString(k);
    HEX_CACHE[k] = s;
    HEX_CACHE_COUNT += 1;
    return s;
}

// ---------- weather helpers ----------
function isNight(hour, sunrise, sunset) {
    return hour < sunrise - 0.5 || hour > sunset + 0.7;
}

function moodFor(code, hour, sunrise, sunset) {
    var c = code | 0;
    var m = {
        rain: 0,
        snow: 0,
        storm: 0,
        fog: 0,
        cover: (c === 0 ? 0.08 : (c === 1 ? 0.3 : (c === 2 ? 0.6 : 1))),
        night: isNight(hour, sunrise, sunset) ? 1 : 0
    };
    if (c === 45 || c === 48)
        m.fog = 1;
    if ((c >= 71 && c <= 77) || c === 85 || c === 86) {
        m.snow = (c === 71 || c === 77 || c === 85) ? 0.5 : 1;
    } else if (c >= 95) {
        m.rain = 1;
        m.storm = 1;
    } else if (c >= 51) {
        m.rain = (c <= 55 ? 0.25 : ((c === 61 || c === 80 || c === 56) ? 0.45 : ((c === 65 || c === 82) ? 1 : 0.7)));
    }
    return m;
}

function sceneFor(code, hour, sunrise, sunset) {
    var m = moodFor(code, hour, sunrise, sunset);
    if (m.snow > 0)
        return SNOW;
    if (m.rain > 0)
        return (m.storm > 0 || m.rain > 0.9) ? STORM : RAIN;
    if (m.fog > 0)
        return FOG;
    if (m.night > 0)
        return NIGHT;
    if (m.cover >= 1)
        return GRAY;
    if (hour < sunrise + 0.8)
        return DAWN;
    if (hour < sunrise + 2.8)
        return MORNING;
    if (hour < sunset - 2.2)
        return NOON;
    if (hour < sunset - 0.7)
        return GOLDEN;
    return DUSK;
}

function isDimmed(code, hour, sunrise, sunset) {
    return isNight(hour, sunrise, sunset) && sceneFor(code, hour, sunrise, sunset) !== NIGHT;
}

function formatClock(t, use24h, showMinutes) {
    var total = Math.round(t * 60);
    var h = fmodPos(Math.floor(total / 60), 24);
    var m = fmodPos(total, 60);
    if (use24h)
        return (h < 10 ? "0" : "") + h + ":" + (m < 10 ? "0" : "") + m;
    var h12 = ((h + 11) % 12) + 1;
    var suffix = h < 12 ? "am" : "pm";
    if (showMinutes)
        return h12 + ":" + (m < 10 ? "0" : "") + m + " " + suffix;
    if (h === 12)
        return "Noon";
    return h12 + " " + suffix;
}

function describeWeather(code, hour, sunrise, sunset, use24h) {
    var c = code | 0;
    var m = moodFor(c, hour, sunrise, sunset);
    if (m.cover < 1 && sunrise !== undefined && sunset !== undefined) {
        if (Math.abs(hour - sunset) < 0.6)
            return "Sunset " + formatClock(sunset, Boolean(use24h), true);
        if (Math.abs(hour - sunrise) <= 0.5)
            return "Sunrise " + formatClock(sunrise, Boolean(use24h), true);
    }
    var n = isNight(hour, sunrise, sunset);
    if (c >= 95) return "Thunderstorm";
    if (c === 85 || c === 86) return "Snow showers";
    if (c >= 80) return c === 82 ? "Heavy showers" : "Showers";
    if (c >= 71) return c === 75 ? "Heavy snow" : (c === 71 ? "Light snow" : "Snow");
    if (c === 66 || c === 67 || c === 56 || c === 57) return "Freezing rain";
    if (c >= 61) return c === 65 ? "Heavy rain" : (c === 61 ? "Light rain" : "Rain");
    if (c >= 51) return "Drizzle";
    if (c >= 45) return "Fog";
    if (c === 3) return "Overcast";
    if (c === 2) return n ? "Some clouds" : "Bright spells";
    return n ? "Clear night" : "Sunny";
}

function weatherIconKind(code, hour, sunrise, sunset) {
    var m = moodFor(code, hour, sunrise, sunset);
    if (m.snow > 0) return "snow";
    if (m.storm > 0) return "storm";
    if (m.rain > 0) return "rain";
    if (m.fog > 0) return "fog";
    if (m.cover >= 0.85) return "cloud";
    if (m.night > 0) return "moon";
    return "sun";
}

function fallbackForecast() {
    var hrs = [];
    // Realistic diurnal showcase across all weather vibes (clear night, dawn, bright day, rain, clear dusk).
    var codes = [
        0, 0, 1, 1, 2, 1,
        0, 0, 1, 2, 2, 1,
        0, 1, 2, 3, 61, 63,
        2, 1, 1, 0, 0, 0
    ];
    for (var i = 0; i < 24; i++) {
        var temp = Math.round((13 - 5.5 * Math.cos(((i - 3) / 24.0) * 2 * Math.PI)) * 10) / 10;
        hrs.push({ temp: temp, code: codes[i] });
    }
    return {
        hours: hrs,
        sunrise: 6.5,
        sunset: 18.2,
        utcOffset: 0
    };
}

function cloneColors(src) {
    var out = [];
    for (var i = 0; i < src.length; i++) {
        out.push({
            ink: src[i].ink.slice(),
            sky: src[i].sky.slice(),
            cloud: src[i].cloud.slice()
        });
    }
    return out;
}

function clonePaints(src) {
    var out = [];
    for (var i = 0; i < src.length; i++) {
        out.push({
            stone: src[i].stone.slice(),
            roof: src[i].roof.slice(),
            rock: src[i].rock.slice(),
            grass: src[i].grass.slice(),
            far: src[i].far.slice(),
            wood: src[i].wood.slice(),
            lake: src[i].lake.slice(),
            glint: src[i].glint,
            lit: src[i].lit
        });
    }
    return out;
}

// ---------- module-level read-only scene geometry cache (.pragma library) ----------
var _sharedStars = null;
var _sceneCache = Object.create(null);

function getSharedStars() {
    if (_sharedStars !== null)
        return _sharedStars;
    var starMaxY = Math.floor(PH * 0.62);
    var stars = [];
    for (var y = 0; y < starMaxY; y++) {
        for (var x = 0; x < PW; x++) {
            var v = hash(x, y);
            if (v > 0.986) {
                stars.push({
                    x: x,
                    y: y,
                    size: hash(y, x),
                    big: v > 0.9988,
                    beat: v * 90000
                });
            }
        }
    }
    _sharedStars = stars;
    return stars;
}

// ---------- per-instance engine state ----------
function createState(initialScene) {
    var artList = [];
    for (var i = 0; i < SCENES; i++)
        artList.push(null);

    var state = {
        sceneKind: "",
        isCastle: false,
        waterMode: "sea",
        horizonPx: SEA_PX,
        shoreY: SEA,
        mistCenterY: 134,
        dawnMistY: 126,
        sunArcHigh: false,
        lanterns: [],
        chimneys: [],
        fountains: [],
        fruits: [],
        mat: new Uint8Array(PIXELS),
        tone: new Float32Array(PIXELS),
        surf: new Uint8Array(PIXELS),
        beachY: new Float32Array(PW),
        skyline: new Int32Array(PW),
        lakeBounds: new Int32Array(PH * 2),
        colors: cloneColors(COLORS_BASE),
        paints: clonePaints(PAINTS_BASE),
        art: artList,
        cloud: new Float32Array(SKY_PX * PW),
        lastCloudCover: -1,
        lastCloudDrift: -1,
        lid: new Float32Array(LID_W * LID_H),
        mist: new Float32Array(LID_W * LID_H),
        bare: new Uint8Array(PIXELS),
        stillBuf: new Uint32Array(PIXELS),
        frameBuf: new Uint32Array(PIXELS),
        stillKey: "",
        stars: null,
        // Row scratch buffers to avoid per-frame allocations
        rowPush: new Float32Array(PW),
        rowSwell: new Float32Array(PW),
        rowGlit: new Float32Array(PW),
        rowFine: new Float32Array(PW),
        rowWash: new Float32Array(PW),
        rowEbb: new Float32Array(PW),
        rows0: new Uint32Array(4),
        rows1: new Uint32Array(4),
        nearBuf: new Int32Array(4),
        breakerLines: [
            new Float32Array(PW),
            new Float32Array(PW),
            new Float32Array(PW),
            new Float32Array(PW)
        ],
        breakerThick: new Float32Array(4),
        breakerFirst: new Float32Array(4),
        breakerLast: new Float32Array(4),
        pick: [
            new Uint8Array(4),
            new Uint8Array(4),
            new Uint8Array(4),
            new Uint8Array(4)
        ]
    };

    state.stars = getSharedStars();

    setScene(state, initialScene || "coast");
    return state;
}

function getScenePalette(state, sceneIdx, dimmed) {
    var idx = clamp(sceneIdx | 0, 0, SCENES - 1);
    var ink = state.colors[idx].ink;
    var panelCol = dimmed ? dimColor(ink[0]) : ink[0];
    return {
        panel: hexString(panelCol),
        future: hexString(ink[1]),
        past: hexString(ink[2]),
        text: hexString(ink[3])
    };
}

// ---------- drawing primitives in layout coordinates ----------
function put(state, lx, ly, m, t) {
    var i = Math.floor(lx * SX);
    var j = Math.floor(ly * SY);
    if (i >= 0 && i < PW && j >= 0 && j < PH) {
        var idx = j * PW + i;
        state.mat[idx] = m;
        state.tone[idx] = clamp(t, 0, 1);
    }
}

function matAt(state, lx, ly) {
    var i = Math.floor(lx * SX);
    var j = Math.floor(ly * SY);
    if (i >= 0 && i < PW && j >= 0 && j < PH)
        return state.mat[j * PW + i];
    return AIR;
}

function box(state, x0, x1, y0, y1, m, t) {
    for (var y = y0; y < y1; y += 0.5) {
        for (var x = x0; x < x1; x += 0.5)
            put(state, x, y, m, t);
    }
}

function masonry(x, y) {
    var row = Math.floor(y / 2);
    var i = Math.floor(x * 2) + (row & 1) * 3;
    var block = Math.floor(i / 6.0);
    var t = (hash(block, row + 400) - 0.5) * 0.17;
    if (fmodPos(y, 2) >= 1.5)
        t -= 0.1;
    else if (fmodPos(i, 6) === 0)
        t -= 0.08;
    return t + speck(x, y) * 0.05;
}

function drawWindow(state, x0, y0, w, h) {
    var lamp = hash(Math.floor(x0 * 3) + 1, Math.floor(y0) + 77);
    var mid = x0 + half(w / 2);
    for (var y = y0; y < y0 + h; y += 0.5) {
        for (var x = x0; x < x0 + w; x += 0.5) {
            var inset = w < 2 ? 0 : Math.max(0, w / 2 - 0.5 - (y - y0) * 0.9);
            if (x < x0 + inset || x >= x0 + w - inset) {
                if (w >= 3)
                    put(state, x, y, STONE, 0.22);
                continue;
            }
            // Guard mullions to w >= 3.5 so narrow windows stay bright at 144x112.
            var bar = (w >= 3.5 && x === mid && y > y0 + 1) || (w >= 3.5 && h >= 6 && fmodPos(y - y0, 3) === 2.5);
            put(state, x, y, bar ? ROOF : WINDOW, bar ? 0.08 : lamp);
        }
    }
    if (w >= 2)
        box(state, x0 - 0.5, x0 + w + 0.5, y0 + h, y0 + h + 0.5, STONE, 1);
}

function roundLight(x, x0, x1) {
    var u = (x + 0.25 - x0) / (x1 - x0);
    return u < 0.26 ? 0.72 + u * 1.05 : 0.99 - (u - 0.26) * 1.15;
}

function drum(state, x0, x1, top, base) {
    for (var y = top; y < base; y += 0.5) {
        for (var x = x0; x < x1; x += 0.5)
            put(state, x, y, STONE, x >= x1 - 0.5 ? 0.03 : roundLight(x, x0, x1) + masonry(x, y));
    }
}

function ring(state, x0, x1, y0) {
    for (var x = x0; x < x1; x += 0.5) {
        put(state, x, y0, STONE, roundLight(x, x0, x1) + 0.2);
        put(state, x, y0 + 0.5, STONE, roundLight(x, x0, x1));
        put(state, x, y0 + 1, STONE, 0.06);
    }
}

function spire(state, cx, r, tip, base) {
    for (var y = tip; y < base + 1; y += 0.5) {
        var k = (y - tip) / (base - tip);
        var wide = 0.3 + (r + 0.2) * (k * 0.93 + 0.07 * Math.pow(k, 6));
        var a = half(cx - wide + 0.25);
        var b = half(cx + wide + 0.25);
        var row = Math.floor((y - tip) / 1.5);
        for (var x = a; x < b; x += 0.5) {
            var u = b - a > 0.5 ? (x - a) / (b - a - 0.5) : 0.4;
            var turn = Math.asin(clamp(u * 2 - 1, -1, 1)) * r * 0.75;
            var t = 0.98 - u * 0.92 + (hash(Math.floor(turn + (row & 1) * 0.5 + 50), row) - 0.5) * 0.2;
            if (fmodPos(y - tip, 1.5) >= 1)
                t -= 0.13;
            var val = y >= base + 0.5 ? 0.02 : (y >= base ? 0.2 - u * 0.1 : ((x >= b - 0.5 && b - a > 1) ? 0.02 : t));
            put(state, x, y, ROOF, val);
        }
    }
    for (var fy = tip - 3; fy < tip; fy += 0.5)
        put(state, cx, fy, ROOF, fy === half(tip - 2) ? 0.75 : 0.2);
}

function turret(state, c, r, tip, eaves, base, collar) {
    var a = half(c + 0.5 - r - 0.5);
    var b = half(c + 0.5 + r + 0.5);
    var inset = collar > 0 ? 0.5 : 0;
    drum(state, a + inset, b - inset, eaves + 1, base);
    if (collar > 0) {
        drum(state, a, b, eaves + 1, eaves + collar);
        ring(state, a, b, eaves + collar - 0.5);
        ring(state, a, b, eaves + 1.5);
    }
    spire(state, c + 0.5, r + 1.4, tip, eaves);
}

function wall(state, x0, x1, top, base, light) {
    for (var y = top; y < base; y += 0.5) {
        for (var x = x0; x < x1; x += 0.5) {
            var baseT = y < top + 1 ? light - 0.35 : (x >= x1 - 0.5 ? 0.15 : light);
            put(state, x, y, STONE, baseT + masonry(x, y));
        }
    }
}

function gable(state, c, r, tip, eaves, base) {
    var cx = c + 0.5;
    for (var y = tip; y < base; y += 0.5) {
        var w = y < eaves ? 0.3 + (r + 0.2) * (y - tip) / (eaves - tip) : r + 0.5;
        var a = half(cx - w + 0.25);
        var b = half(cx + w + 0.25);
        for (var x = a; x < b; x += 0.5) {
            var val;
            if (x >= b - 0.5)
                val = 0.05;
            else if (y < eaves)
                val = x < a + 1 ? 1 : (x >= b - 1 ? 0.3 : (x < a + 1.5 ? 0.3 : 0.8 + masonry(x, y)));
            else
                val = x < a + 0.5 ? 1 : 0.8 + masonry(x, y) - (x >= b - 1.5 ? 0.25 : 0);
            put(state, x, y, STONE, val);
        }
    }
    for (var fy = tip - 2; fy < tip; fy += 0.5)
        put(state, cx, fy, STONE, fy === half(tip - 1.5) ? 1 : 0.4);
}

function shingles(state, x, y, top, light) {
    var row = Math.floor((y - top) / 1.5);
    var t = light + (hash(Math.floor(x * 0.8 + (row & 1) * 0.5), row + 7) - 0.5) * 0.22 - (fmodPos(y - top, 1.5) >= 1 ? 0.14 : 0);
    put(state, x, y, ROOF, t);
}

function along(pts, at) {
    for (var i = 1; i < pts.length; i++) {
        if (at <= pts[i][0])
            return mix(pts[i - 1][1], pts[i][1], clamp((at - pts[i - 1][0]) / (pts[i][0] - pts[i - 1][0]), 0, 1));
    }
    return pts[pts.length - 1][1];
}

function crag(state, edge, middle) {
    var xStart = edge[0][0];
    var xEnd = edge[edge.length - 1][0];
    for (var x = xStart; x < xEnd; x += 0.5) {
        var from = half(along(edge, x) + (noise(x / 1.3, 51) - 0.5) * 2);
        for (var y = from; y < SHORE; y += 0.5) {
            var joint = middle + (y - 134) * 0.15 + (noise(y / 5, middle) - 0.5) * 6;
            var left = x < joint;
            var wob = (noise(x / 9, y / 9 + 40) - 0.5) * 7 + (noise(x / 2.2, y / 2.2 + 9) - 0.5) * 1.8;
            var slant = left ? x + y * 0.95 : 400 - x + y * 0.8;
            var p = (slant + wob) / 10.5;
            var slab = Math.floor(p);
            var fp = p - slab;
            var q = (left ? y - x * 0.5 : y + x * 0.5) / 13 + hash(slab, left ? 1 : 0) * 7 + (noise(x / 2, y / 2 + 80) - 0.5) * 0.12;
            var fq = q - Math.floor(q);
            var rank = hash(slab, Math.floor(q) + 300);
            var t;
            if (left) {
                t = fp < 0.1 ? 0.02 : (fp < 0.3 ? 0.26 : (fp < 0.36 ? 1 : (fp < 0.62 ? 0.92 - rank * 0.3 : 0.62 - rank * 0.2 - (fp - 0.62) * 0.7)));
            } else {
                t = fp < 0.1 ? 0.02 : (fp < 0.42 ? 0.28 : (fp < 0.8 ? 0.8 - rank * 0.35 : (fp > 0.94 ? 0.75 : 0.42)));
            }
            if (fq > 0.93)
                t = 0.06;
            else if (fq > 0.76)
                t *= 0.6;
            else if (fq < 0.06)
                t += 0.15;
            if (Math.abs(x - joint) < 1)
                t = 0.05;
            var vein = noise((x + (left ? y : -y)) / 1.6, (left ? y - x : y + x) / 7);
            t += (vein - 0.5) * 0.26;
            if (Math.abs(noise(x / 4 + 30, y / 4) - 0.5) < 0.025 && t > 0.3)
                t *= 0.5;
            t *= 1 - 0.4 * smooth((y - 140) / 18);
            var moss = noise(x / 7, y / 4 + 70) + (noise(x / 1.5, y / 1.2 + 70) - 0.5) * 0.35 - (y - from) / 24 - (y - 136) / 40;
            var green = moss > 0.22 && t > 0.1;
            put(state, x, y, green ? GRASS : ROCK, y >= SHORE - 0.5 ? 0.02 : t + speck(x, y) * (green ? 0.3 : 0.1));
        }
    }
}

function fir(state, cx, base, height, m, t) {
    var step = Math.max(1.5, height / 9);
    for (var y = 0; y < height; y += 0.5) {
        var k = y / height;
        var tier = fmodPos(y, step) / step;
        var wide = y < 1.5 ? 0.25 : height * 0.25 * k * (0.45 + 0.7 * tier);
        var l = wide + speck(cx * 3, y) * 1.6 * k;
        var r = wide + speck(cx * 5 + 9, y) * 1.6 * k;
        if (y > height - 1.5) {
            l = Math.max(0.5, height * 0.02);
            r = l;
        }
        var xMin = -half(Math.max(l, 0));
        var xMax = Math.max(r, 0);
        for (var x = xMin; x <= xMax; x += 0.5) {
            if (y < 2 || tier < 0.85 || hash(Math.floor((cx + x) * 2), Math.floor(y * 2)) > 0.35)
                put(state, cx + x, base - height + y, m, t + (x < 0 ? 0.12 : 0) * (m !== FRONT ? 1 : 0));
        }
    }
}

function beach(x) {
    return 166 - 5 * smooth((x - 120) / 90) + 2.5 * smooth((60 - x) / 60) + (noise(x / 13, 71) - 0.5) * 3;
}

// ---------- scene builders ----------
function buildCastle(state) {
    var x, y, i, row, x0, y0, top;
    // Mountains on both sides, wooded hills, lake
    for (x = 0; x < LW; x += 0.5) {
        var l = x < 14 ? 105 + Math.abs(x - 11) * 0.55 : 107 + (x - 14) * 0.72;
        var r = x > 214 ? 101 + (x - 214) * 0.25 : 101 + (214 - x) * 0.68;
        var mTop = Math.min(l, r) + (noise(x / 3, 11) - 0.5) * 5 + (noise(x, 12) - 0.5) * 1.2;
        var second = Math.min(118 + x * 0.33, 116 + (230 - x) * 0.3) + (noise(x / 5, 21) - 0.5) * 5 + (noise(x / 0.8, 22) - 0.5) * 1.2;
        for (y = half(Math.max(mTop, 0)); y < SHORE; y += 0.5) {
            var spine = (x < 115 ? 11 : 214) + (y - 102) * 0.35 + (noise(y / 4, 8) - 0.5) * 9;
            var gully = noise((x + y) / 4, y / 6) * 0.6 + noise((x - y * 0.6) / 1.4, y / 3 + 30) * 0.4;
            put(state, x, y, FAR, (x < spine ? 0.85 : 0.42) + (gully - 0.5) * 0.6 + (y - 120) * 0.008);
            if (y > second)
                put(state, x, y, FAR, 0.14 + (y - second) * 0.008 + (noise(x / 2, y / 2) - 0.5) * 0.12);
        }
        var woods = Math.min(126 + x * 0.12, 124 + (230 - x) * 0.1);
        for (y = half(woods + 6); y < SHORE; y += 0.5)
            put(state, x, y, HILL, 0.15 + (y - woods) * 0.014);
    }
    for (row = 0; row < 3; row++) {
        for (x = row * 0.7; x < LW; x += 1.8) {
            var base = Math.min(131 + x * 0.12, 129 + (230 - x) * 0.1) + row * 4;
            fir(state, half(x + hash(Math.floor(x * 2), 60 + row)), base + 2, 7 + hash(Math.floor(x * 2), 61 + row) * 7, HILL, 0.62 - row * 0.2 + hash(Math.floor(x * 2), 62) * 0.16);
        }
    }
    box(state, 0, LW, 143, LH, LAKE, 0);

    // Viaduct
    for (x = 98; x < 143; x += 0.5) {
        for (y = 133; y < SHORE - 0.5; y += 0.5) {
            var bay = fmodPos(x - 97, 4);
            if (y < 133.5)
                put(state, x, y, STONE, 1);
            else if (y < 134)
                put(state, x, y, STONE, 0.5);
            else if (y < 136.5)
                put(state, x, y, fmodPos(x, 1.5) === 0 ? STONE : WINDOW, fmodPos(x, 1.5) === 0 ? 0.7 : 1);
            else if (y < 137)
                put(state, x, y, STONE, 1);
            else if (y < 139)
                put(state, x, y, STONE, (y >= 138.5 ? 0.15 : 0.68) + masonry(x, y));
            else {
                var archIn = Math.max(0, 1.2 - (y - 139) * 0.8);
                if (bay >= 1 - archIn && bay < 3 + archIn)
                    put(state, x, y, STONE, (bay < 1.5 ? 0.95 : (bay < 2.5 ? 0.6 : 0.22)) - (y - 139) * 0.012 + masonry(x, y) * 0.6);
                else
                    put(state, x, y, WINDOW, 1);
            }
        }
    }

    var west = [[23, 157], [27, 150], [31, 144], [35, 138], [37, 134], [100, 134], [105, 141], [109, 149], [115, 158]];
    var east = [[126, 157], [133, 149], [138, 142], [142, 135], [208, 135], [213, 141], [217, 147], [223, 158]];
    crag(state, west, 78);
    crag(state, east, 172);

    // Great hall
    for (y = 103; y < 116; y += 0.5) {
        for (x = half(44 - (y - 103) * 7 / 12); x < 73; x += 0.5) {
            if (y < 104)
                put(state, x, y, ROOF, y === 103 ? 0.05 : 0.95);
            else
                shingles(state, x, y, 103, 0.9 - (y - 103) * 0.035 - (x - 37) * 0.006);
        }
    }
    for (i = 0; i < 5; i++) {
        x0 = 45 + i * 5.5;
        y0 = 106.5;
        for (y = 0; y < 3; y += 0.5) {
            for (x = -y * 0.5; x <= y * 0.5; x += 0.5)
                put(state, x0 + x, y0 + y - 1, ROOF, x < 0 ? 1 : 0.1);
        }
        put(state, x0, y0 + 1.5, WINDOW, hash(i, 5));
        put(state, x0, y0 + 1, WINDOW, hash(i, 5));
    }
    wall(state, 37, 70, 116, 132, 0.55);
    ring(state, 37, 70, 117);
    box(state, 37, 70, 126, 126.5, STONE, 0.9);
    for (x = 38; x < 70; x += 3) {
        var lamp = hash(Math.floor(x), 118);
        for (y = 119; y < 126; y += 0.5) {
            for (i = 0; i < 1.5; i += 0.5) {
                if (y > 119 || i === 0.5)
                    put(state, x + i - 0.5, y, WINDOW, lamp);
            }
        }
        box(state, x - 0.5, x + 1, 127.5, 131, STONE, 0.12);
        top = 110.5 + fmodPos(x, 2) * 1.5;
        for (y = top; y < 132; y += 0.5) {
            put(state, x + 1, y, STONE, y < top + 1.5 ? 0.8 : 1);
            if (y > top + 1)
                put(state, x + 1.5, y, STONE, 0.72 + masonry(x, y));
            if (y > top + 2)
                put(state, x + 2, y, STONE, y < 116 ? 0.05 : 0.22);
            if (y > 122)
                put(state, x + 0.5, y, STONE, 0.9);
        }
    }
    for (y = 104; y < 118; y += 0.5) {
        x = half(73 - (y - 104) * 5 / 13);
        put(state, x - 1, y, STONE, 1);
        put(state, x - 0.5, y, STONE, 0.9);
        put(state, x, y, STONE, 0.6);
        put(state, x + 0.5, y, STONE, 0.35);
        put(state, x + 1, y, STONE, 0.05);
    }
    turret(state, 42, 1, 94, 100, 106, 0);
    turret(state, 56, 1.5, 85, 99, 106, 0);
    turret(state, 72.5, 1, 94, 100, 109, 0);
    drawWindow(state, 42, 102.5, 1, 2);
    drawWindow(state, 56, 102, 1, 2.5);

    // Great tower
    drum(state, 75, 94, 97, 134);
    for (row = 0; row < 7; row++) {
        for (i = 0; i < 5; i++) {
            x = half(84.5 + 8.6 * Math.sin((i - 2) * 0.52 + (row & 1) * 0.26));
            if (hash(i, row + 60) > 0.2 && x < 92.5)
                drawWindow(state, x, 101 + row * 3.5, (x < 78 || x > 90) ? 0.5 : 1, 1.5);
        }
    }
    for (x = 74; x < 95; x += 0.5) {
        put(state, x, 115, STONE, x < 81 ? 0.5 : 1);
        if (x > 80) {
            put(state, x, 115.5, STONE, 0.6);
            put(state, x, 116, STONE, 0.08);
        }
    }
    drum(state, 73, 96, 90, 98);
    ring(state, 73, 96, 90.5);
    ring(state, 73, 96, 95.5);
    for (i = -4; i <= 4; i++) {
        x = half(84.5 + 11 * Math.sin(i * 0.33));
        drawWindow(state, x, 92, Math.abs(i) > 3 ? 0.5 : 1, 2.5);
    }
    for (x = 74; x < 95; x += 0.5) {
        if (fmodPos(x, 1.5) < 1)
            put(state, x, 97, STONE, roundLight(x, 74, 95));
        else {
            put(state, x, 97, STONE, 0.05);
            put(state, x, 97.5, STONE, 0.05);
        }
    }
    box(state, 75, 94, 98, 98.5, STONE, 0.12);
    spire(state, 84.5, 11.8, 54, 89);
    for (row = 0; row < 7; row++) {
        for (i = -2; i <= 2; i++) {
            y = 61 + row * 4;
            x = half(84.5 + (y - 54) / 35 * 11 * Math.sin(i * 0.55 + (row & 1) * 0.27));
            if (matAt(state, x + 1, y) !== ROOF || matAt(state, x - 1, y) !== ROOF || hash(i + 9, row + 20) < 0.3)
                continue;
            put(state, x, y - 0.5, ROOF, 1);
            put(state, x + 0.5, y, ROOF, 0.05);
            put(state, x - 0.5, y, ROOF, 0.9);
            put(state, x, y, WINDOW, hash(i + 9, row));
            put(state, x, y + 0.5, WINDOW, hash(i + 9, row));
        }
    }
    // Bracket turret on great tower roof
    for (y = 71; y < 83; y += 0.5) {
        for (x = 78; x < 79.5 - Math.max(0, y - 78) * 0.5; x += 0.5) {
            if (matAt(state, x, y) === ROOF)
                put(state, x, y, ROOF, 0.1);
        }
    }
    for (y = 77.5; y < 83; y += 0.5) {
        for (x = half(73.5 + Math.pow((y - 77.5) / 5.5, 1.4) * 3); x < 78 - (y - 77.5) * 0.2; x += 0.5)
            put(state, x, y, STONE, roundLight(x, 73, 78.5) - 0.12 - (y - 77.5) * 0.05 - (fmodPos(y, 2) >= 1.5 ? 0.2 : 0));
    }
    drum(state, 73, 78.5, 71, 77.5);
    ring(state, 72.5, 79, 76.5);
    spire(state, 75.5, 3.3, 62, 70.5);
    drawWindow(state, 75, 73, 1, 2.5);
    drawWindow(state, 77.5, 73, 0.5, 2.5);

    // Chapel
    for (y = 108; y < 119; y += 0.5) {
        for (x = half(72 - (y - 108) / 4); x < 77 - (y - 108) / 3; x += 0.5)
            shingles(state, x, y, 108, y < 108.5 ? 0.1 : 0.72 - (y - 108) * 0.03);
    }
    wall(state, 69, 73, 117, 128, 0.7);
    drawWindow(state, 70, 120, 1, 5);
    gable(state, 77, 5, 107, 119, 128);
    put(state, 77, 110.5, WINDOW, 0.3);
    put(state, 77.5, 110.5, WINDOW, 0.3);
    put(state, 77, 111, WINDOW, 0.3);
    put(state, 77.5, 111, WINDOW, 0.3);
    drawWindow(state, 76, 114, 3, 12.5);
    for (i = 0; i < 2; i++) {
        x = i ? 82 : 72;
        box(state, x, x + 0.5, 116, 128, STONE, 1);
        box(state, x + 0.5, x + 1, 116.5, 128, STONE, 0.6);
        box(state, x + 1, x + 1.5, 117, 128, STONE, 0.1);
        put(state, x, 115.5, STONE, 0.8);
    }

    // Middle court
    for (y = 109; y < 117; y += 0.5) {
        for (x = 94; x < 114; x += 0.5)
            shingles(state, x, y, 109, y < 109.5 ? 0.1 : (y >= 116.5 ? 0 : 0.78 - (y - 109) * 0.05));
    }
    turret(state, 98, 1, 103, 107, 110, 0);
    turret(state, 109, 1, 102, 107, 111, 0);
    wall(state, 94, 114, 117, 134, 0.72);
    ring(state, 94, 114, 118);
    drawWindow(state, 104, 121.5, 5, 9);
    drawWindow(state, 98, 122.5, 2, 6);
    drawWindow(state, 111, 122.5, 1, 5);
    box(state, 94, 114, 132, 132.5, STONE, 0.95);
    box(state, 94, 114, 132.5, 133, STONE, 0.3);
    turret(state, 120, 1.4, 98, 106, 134, 0);
    drawWindow(state, 120, 109, 1, 2);
    turret(state, 116, 3.6, 88, 113, 134, 5);
    drawWindow(state, 113.5, 115.5, 1, 1.5);
    drawWindow(state, 116, 115.5, 1, 1.5);
    drawWindow(state, 118.5, 115.5, 0.5, 1.5);
    drawWindow(state, 115.5, 122, 1.5, 4);
    drawWindow(state, 117, 128, 1, 3);
    wall(state, 121, 128, 125, 134, 0.62);
    for (x = 120; x < 128; x += 0.5) {
        put(state, x, 124.5, GRASS, 0.8);
        put(state, x, 125, GRASS, 0.4);
        if (fmodPos(x, 1.5) < 0.5)
            put(state, x, 124, GRASS, 0.9);
    }
    ring(state, 120.5, 128, 126.5);
    drawWindow(state, 121.5, 129, 2, 4);
    drawWindow(state, 124.5, 129, 2, 4);

    // Tall keep and spires
    turret(state, 131, 3.4, 98, 112, 134, 5);
    drawWindow(state, 129, 114.5, 1, 1.5);
    drawWindow(state, 131.5, 114.5, 1, 1.5);
    drawWindow(state, 130, 120, 1, 4);
    drawWindow(state, 132, 126, 1, 4);
    turret(state, 153, 1.8, 70, 84, 112, 4);
    turret(state, 157, 1.2, 74, 83, 112, 0);
    drawWindow(state, 153, 86, 1, 1.5);
    drum(state, 140, 155, 90, 134);
    for (y = 80; y < 100; y += 0.5) {
        for (x = half(147 + (y - 80) / 5); x < Math.min(150 + (y - 80) / 2, 154.5); x += 0.5)
            shingles(state, x, y, 80, x < 148.5 + (y - 80) / 5 ? 0.8 : 0.32);
    }
    for (y = 91; y < 112; y += 6) {
        ring(state, 150, 156, y);
        drawWindow(state, 152, y + 2, 1, 3);
        drawWindow(state, 154, y + 2, 0.5, 3);
    }
    gable(state, 146, 4, 80, 88, 118);
    drawWindow(state, 145, 86, 3, 3.5);
    drawWindow(state, 146, 94, 1.5, 5);
    drawWindow(state, 146, 102, 1.5, 5);
    ring(state, 142.5, 150.5, 91);
    box(state, 142, 142.5, 88, 118, STONE, 1);
    box(state, 140, 141, 86, 118, STONE, 0.55);
    box(state, 141, 142, 86, 118, STONE, 0.06);
    turret(state, 141.5, 1, 81, 87, 92, 0);
    turret(state, 159, 3.6, 85, 102, 134, 6);
    drawWindow(state, 157, 104.5, 1, 2);
    drawWindow(state, 159.5, 104.5, 1, 2);
    ring(state, 156, 163, 117.5);
    drawWindow(state, 158, 111, 1, 4);
    drawWindow(state, 160, 121, 1, 4);
    drawWindow(state, 157, 124, 1, 4);
    turret(state, 139, 1, 104, 111, 114, 0);
    gable(state, 139, 3, 113, 119, 134);
    drawWindow(state, 138, 119, 3, 6);
    drawWindow(state, 138, 128.5, 3, 4.5);
    ring(state, 136.5, 142.5, 126.5);

    // East wing
    turret(state, 178, 4, 87, 104, 134, 0);
    turret(state, 190, 4.4, 84, 103, 134, 0);
    for (y0 = 109; y0 < 122; y0 += 6) {
        ring(state, 173.5, 183, y0);
        ring(state, 185, 195, y0);
    }
    for (y0 = 105.5; y0 < 130; y0 += 6) {
        drawWindow(state, 175.5, y0, 1, 3);
        drawWindow(state, 178, y0, 1, 3);
        drawWindow(state, 180.5, y0, 0.5, 3);
        drawWindow(state, 187, y0, 1, 3);
        drawWindow(state, 189.5, y0, 1, 3);
        drawWindow(state, 192, y0, 1, 3);
    }
    for (y = 115; y < 124; y += 0.5) {
        for (x = half(163 - (y - 115) / 3); x < 187 + (y - 119) / 2; x += 0.5) {
            if (x < 166 || (x > 171 && y >= 117)) {
                if (Math.abs(y - 117) < 0.4 || y === 120.5 || y >= 123.5)
                    put(state, x, y, ROOF, 0.03);
                else
                    shingles(state, x, y, 115, y === 121 ? 1 : 0.8 - (y - 115) * 0.03);
            }
        }
    }
    wall(state, 161, 190, 124, 134, 0.7);
    ring(state, 173, 189, 125);
    for (x = 174; x < 188; x += 2) {
        drawWindow(state, x, 127.5, 1, 4.5);
        box(state, x + 1.5, x + 2, 127, 132.5, STONE, 1);
    }
    drawWindow(state, 162, 126, 1.5, 5);
    turret(state, 169, 1, 104, 114, 116, 0);
    gable(state, 169, 4, 114, 121, 136);
    drawWindow(state, 168, 120, 3, 8);
    drawWindow(state, 168, 130, 3, 5.5);
    ring(state, 164.5, 174.5, 128.5);
    turret(state, 150, 3.7, 95, 110, 142, 6);
    drawWindow(state, 148, 112.5, 1, 2);
    drawWindow(state, 150, 112.5, 1, 2);
    drawWindow(state, 152, 112.5, 0.5, 2);
    drawWindow(state, 149, 119, 1, 4);
    drawWindow(state, 151, 126, 1, 4);
    drawWindow(state, 149, 133, 1, 4);

    // Terraces along the cliff
    for (y = 133; y < 137; y += 0.5) {
        for (x = 171; x < 210; x += 0.5)
            put(state, x, y, STONE, y < 133.5 ? 1 : (y < 134 ? 0.8 : (y < 134.5 ? 0.2 : (y >= 136 ? 0.1 : 0.62 + masonry(x, y)))));
    }
    for (x = 171; x < 210; x += 1.5) {
        put(state, x, 132.5, STONE, 0.9);
        put(state, x + 0.5, 132.5, STONE, 0.5);
    }
    fir(state, 202, 133, 9, WOOD, 0.05);
    fir(state, 198, 133, 5, WOOD, 0.2);
    fir(state, 206, 133, 4, WOOD, 0.15);
    for (y = 131; y < 135; y += 0.5) {
        for (x = 34; x < 58; x += 0.5)
            put(state, x, y, STONE, y < 131.5 ? 0.4 : (y < 132.5 ? 1 : (y >= 134 ? 0.04 : 0.75 + masonry(x, y))));
    }
    for (y = 127; y < 134; y += 0.5) {
        for (x = 65; x < 100; x += 0.5) {
            var post = fmodPos(x, 1.5);
            var tv = y < 127.5 ? 1 : (y < 128 ? 0.75 : (y < 128.5 ? 0.1 : (y < 129 ? 1 : (y < 129.5 ? 0.7 : (y >= 133 ? 0.6 + masonry(x, y) : (post === 0 ? 0.85 : (post === 0.5 && (y === 130.5 || y === 131) ? 0.5 : 0.08)))))));
            put(state, x, y, STONE, tv);
        }
    }
    for (x = 73; x < 100; x += 12.5) {
        box(state, x, x + 0.5, 126.5, 135, STONE, 1);
        box(state, x + 0.5, x + 1.5, 126.5, 135, STONE, 0.7);
        box(state, x + 1.5, x + 2, 127, 135, STONE, 0.1);
    }
    turret(state, 61, 3, 120, 127, 139, 0);
    ring(state, 57.5, 65.5, 128.5);
    drawWindow(state, 60, 131, 1, 3);
    drawWindow(state, 63, 131, 1, 3);
    for (x = 101; x < 142; x += 8) {
        box(state, x, x + 0.5, 130.5, 133, ROOF, 0.1);
        put(state, x, 130, WINDOW, 0.01);
        put(state, x, 129.5, WINDOW, 0.01);
        put(state, x + 0.5, 130, WINDOW, 0.01);
    }

    // Boathouse & jetty
    for (y = 149; y < 161; y += 0.5) {
        for (x = 82; x < 92; x += 0.5) {
            if (y > 153 || x > 82 + (153 - y) / 3) {
                if (y < 149.5)
                    put(state, x, y, ROOF, 1);
                else if (y < 153)
                    shingles(state, x, y, 149, 0.66);
                else
                    put(state, x, y, y < 154 ? ROOF : STONE, y < 154 ? 0.03 : 0.32 + masonry(x, y));
            }
        }
    }
    drawWindow(state, 84, 155.5, 1, 2.5);
    drawWindow(state, 87.5, 155.5, 1, 2.5);
    gable(state, 94, 3, 149, 155, 161);
    drawWindow(state, 93, 153.5, 3, 7.5);
    box(state, 97, 104, 158, 158.5, STONE, 0.7);
    for (x = 98; x < 104; x += 2)
        box(state, x, x + 0.5, 158.5, 160, ROOF, 0.1);

    // Foreground shore silhouette
    for (x = 0; x < LW; x += 0.5) {
        var edge = LH - 14 * (1 - smooth(x / 70)) - 12 * smooth((x - 165) / 65) - 1 + noise(x / 2, 90);
        for (y = half(edge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
        if (x < 60 || x > 174) {
            for (var n = 0; n < 2; n++) {
                if (speck(x, 20 + n) > -0.1) {
                    var lean = speck(x, 40 + n) * 0.9;
                    var len = 2 + hash(Math.floor(x * 2), 30 + n) * 8;
                    for (i = 0; i < len; i += 0.5)
                        put(state, x + lean * i * i / len, edge - i, FRONT, 0);
                }
            }
        }
    }
    var firs = [[8, 174, 44], [22, 175, 27], [33, 176, 13], [221, 175, 45], [207, 176, 29], [197, 177, 13]];
    for (i = 0; i < firs.length; i++)
        fir(state, firs[i][0], firs[i][1], firs[i][2], FRONT, 0);
}

function stack(state, cx, r, top, foot, lean, archX, archR, archH) {
    for (var y = top - 3; y < foot; y += 0.5) {
        var k = clamp((y - top) / (foot - top), 0, 1);
        var w = r * (0.5 + 0.5 * Math.pow(k, 0.8));
        var mid = cx + lean * (1 - k);
        var l = mid - w - (noise(y / 5, cx) - 0.5) * r * 0.34;
        var e = mid + w + (noise(y / 4, cx + 9) - 0.5) * r * 0.34;
        for (var x = half(l); x < e; x += 0.5) {
            var crown = top + (noise(x / 3.5, cx + 20) - 0.5) * 6 + Math.pow(Math.abs(x - mid) / (w + 0.1), 3) * 5;
            var u = (x - l) / (e - l);
            if (y < crown)
                continue;
            var ax = (x - archX) / Math.max(archR, 0.1);
            var ay = (foot - y) / Math.max(archH, 0.1);
            if (archR > 0 && Math.abs(ax) < 1 && ay < Math.sqrt(1 - ax * ax) + (noise(x, y / 2) - 0.5) * 0.12)
                continue;
            var column = noise(x / 1.5 + (y - top) * 0.05, y / 13 + cx);
            var ledge = noise(x / 6, y / 2.1 + cx);
            var t = u < 0.16 ? 0.95 : 0.84 - u * 0.74;
            t += (column - 0.5) * 0.55 + (ledge - 0.5) * 0.3;
            if (column < 0.3)
                t -= 0.2;
            if (archR > 0 && ax >= 1 && ax < 1.35 && ay < 0.9)
                t = 0.85;
            if (y > foot - 4 - noise(x / 2, 5) * 2)
                t *= 0.4;
            var moss = 3 + noise(x / 2, cx + 40) * 6 - (y - crown);
            put(state, x, y, moss > 0 ? GRASS : ROCK, moss > 0 ? 0.85 - u * 0.55 + speck(x, y) * 0.3 : t + speck(x, y) * 0.1);
        }
    }
}

function groundAt(state, x) {
    for (var y = 60; y < SHORE; y += 0.5) {
        var m = matAt(state, x, y);
        if (m === ROCK || m === GRASS)
            return y;
    }
    return SHORE;
}

function grove(state, x0, x1, step, low, high, seed) {
    for (var x = x0; x < x1; x += step * (0.7 + hash(Math.floor(x * 2), seed) * 0.6)) {
        var size = low + hash(Math.floor(x * 2), seed + 1) * (high - low);
        var mid = 1 - Math.abs((x - x0) / (x1 - x0) - 0.5);
        fir(state, half(x), groundAt(state, x) + 1.5, size * (0.55 + 0.5 * mid), HILL, 0.3 + hash(Math.floor(x * 2), seed + 2) * 0.35);
    }
}

function driftwood(state, x0, y0, len, thick, slope, m) {
    for (var u = 0; u < len; u += 0.25) {
        var y = y0 + u * slope + (noise(u / 6, x0) - 0.5) * 1.6;
        var w = thick * (1 - 0.45 * u / len);
        for (var v = 0; v < w; v += 0.5) {
            var tv = m === FRONT ? 0 : (v >= w - 0.5 ? 1 : (v < 0.5 ? 0.1 : 0.82 - 0.5 * (1 - v / w) + (noise(u / 3, v * 2 + x0) - 0.5) * 0.5));
            put(state, x0 + u, y - v, m, tv);
        }
    }
}

function buildCoast(state) {
    var x, y, i;
    // Distant coastal headlands
    for (x = 0; x < LW; x += 0.5) {
        var a = SEA - 15 * smooth((x - 128) / 60) - (noise(x / 9, 31) - 0.3) * 6 * smooth((x - 118) / 26) - noise(x / 1.3, 32) * 2 * smooth((x - 124) / 12);
        var b = SEA - 8 * smooth((36 - x) / 34) - noise(x / 7, 33) * 4 * smooth((44 - x) / 26);
        for (y = half(a); y < SEA; y += 0.5)
            put(state, x, y, FAR, 0.75 - (x - 128) * 0.003 + (noise(x / 3, y / 3) - 0.5) * 0.4);
        for (y = half(b); y < SEA; y += 0.5)
            put(state, x, y, FAR, 0.55 + (noise(x / 3, y / 3 + 9) - 0.5) * 0.3);
        var c = SEA + 1 - 11 * smooth((x - 160) / 40) - noise(x / 5, 35) * 4 * smooth((x - 152) / 16);
        for (y = half(c); y < SEA + 1; y += 0.5)
            put(state, x, y, FAR, 0.12 + (noise(x / 2, y / 2) - 0.5) * 0.12);
    }
    box(state, 0, LW, SEA, LH, LAKE, 0);

    // Basalt sea stacks (far to near)
    stack(state, 121, 3.4, 113, 128, 0, 0, 0, 0);
    stack(state, 130, 2.2, 117, 127, 0.5, 0, 0, 0);
    stack(state, 152, 13, 101, 134, 2, 148, 5.2, 21);
    grove(state, 145, 163, 2.6, 5, 10, 300);
    stack(state, 20, 6, 108, 135, 1.5, 0, 0, 0);
    grove(state, 17, 26, 2.4, 4, 8, 310);
    stack(state, 44, 4.2, 103, 140, -1.5, 0, 0, 0);
    stack(state, 70, 19, 88, 143, -2, 0, 0, 0);
    grove(state, 57, 81, 2.1, 8, 16, 320);
    stack(state, 94, 3.6, 109, 145, 1.5, 0, 0, 0);
    stack(state, 100, 1.8, 126, 146, 0, 0, 0, 0);
    stack(state, 34, 2.6, 131, 144, 0, 0, 0, 0);

    // Near bluff, forest, keeper's house, lighthouse
    var bluff = [[171, 157], [174, 149], [177, 141], [180, 131], [184, 121], [188, 115], [194, 112], [214, 111], [222, 107], [230.5, 104]];
    crag(state, bluff, 150);
    for (x = 184; x < LW; x += 0.5) {
        var bTop = half(along(bluff, x)) - 0.5;
        var bEnd = bTop + 3 + noise(x / 2, 44) * 4;
        for (y = bTop; y < bEnd; y += 0.5)
            put(state, x, y, GRASS, 0.85 - (bEnd - y < 2 ? 0.5 : 0) + speck(x, y) * 0.3);
    }
    grove(state, 207, 231, 2.2, 15, 27, 330);
    grove(state, 213, 231, 2.6, 9, 15, 340);

    for (y = 104.5; y < 112; y += 0.5) {
        for (x = 203; x < 213; x += 0.5) {
            if (y < 108) {
                if (x > 203 + (108 - y) * 0.3 && x < 213 - (108 - y) * 0.3)
                    shingles(state, x, y, 104.5, 0.75 - (x - 203) * 0.03);
            } else if (x >= 203.5 && x < 212.5) {
                put(state, x, y, STONE, y < 108.5 ? 0.1 : (x < 204 ? 1 : 0.72 - (x - 203) * 0.02));
            }
        }
    }
    box(state, 210, 211, 102.5, 105, STONE, 0.5);
    drawWindow(state, 205, 109, 1, 1.5);
    drawWindow(state, 207.5, 109, 1, 1.5);
    drawWindow(state, 210, 109, 1, 1.5);

    // Lighthouse tower with red stripe
    for (y = 90; y < 113; y += 0.5) {
        var tw = 2.3 + (y - 90) * 0.055;
        for (x = half(196.5 - tw); x < 196.5 + tw; x += 0.5) {
            var tu = (x - 196.5 + tw) / (2 * tw);
            put(state, x, y, (y >= 97 && y < 102) ? ROOF : STONE, tu < 0.3 ? 1 : 1.05 - tu * 0.85);
        }
    }
    drawWindow(state, 196, 104, 1, 2);
    drawWindow(state, 196, 94, 1, 2);
    box(state, 193, 200, 89, 90, STONE, 0.95);
    box(state, 193, 200, 90, 90.5, STONE, 0.1);
    for (x = 193; x < 200; x += 1)
        put(state, x, 88, ROOF, 0.1);
    box(state, 194.5, 198.5, 85, 89, WINDOW, 0.001);
    box(state, 194.5, 195, 85, 89, ROOF, 0.1);
    box(state, 198, 198.5, 85, 89, ROOF, 0.05);
    for (y = 81.5; y < 85; y += 0.5) {
        var rw = 0.4 + (y - 81.5) * 0.75;
        for (x = half(196.5 - rw); x < 196.5 + rw; x += 0.5)
            put(state, x, y, ROOF, x < 196.5 ? 0.85 : 0.3);
    }
    box(state, 196, 196.5, 80, 81.5, ROOF, 0.2);

    // Surf distance map under sea stacks
    state.surf.fill(0);
    for (var px = 0; px < PW; px++) {
        var since = 99;
        for (var py = SEA_PX; py < PH; py++) {
            var matVal = state.mat[py * PW + px];
            if (matVal === ROCK)
                since = 0;
            else if (matVal === LAKE && since < 4)
                state.surf[py * PW + px] = ++since;
        }
    }

    // Sand, pebbles, driftwood
    for (x = 0; x < LW; x += 0.5) {
        var bY = beach(x);
        for (y = half(bY); y < LH; y += 0.5) {
            var wet = y - bY;
            put(state, x, y, SAND, (wet < 5 ? 0.16 + wet * 0.05 : 0.52) + (noise(x / 9, y / 1.6) - 0.5) * 0.35 + speck(x, y) * 0.22);
        }
    }
    for (i = 0; i < 26; i++) {
        x = hash(i, 401) * LW;
        y = beach(x) + 2 + hash(i, 402) * 9;
        put(state, x, y, ROCK, 0.7);
        put(state, x + 0.5, y, ROCK, 0.25);
        put(state, x, y + 0.5, SAND, 0.05);
    }
    box(state, 116, 152, 176.5, 177.5, SAND, 0);
    box(state, 88, 106, 173.5, 174.5, SAND, 0);
    driftwood(state, 116, 177, 36, 4, -0.05, STONE);
    driftwood(state, 134, 173, 12, 2, -0.4, STONE);
    driftwood(state, 88, 174, 18, 2.5, 0.03, STONE);

    // Foreground dune, beach grass, driftwood, firs
    for (x = 0; x < LW; x += 0.5) {
        var edge = LH - 15 * (1 - smooth(x / 80)) - 9 * smooth((x - 170) / 60) - 1.5 + noise(x / 2, 90);
        for (y = half(edge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
        if (x < 74 || x > 168) {
            for (var gn = 0; gn < 2; gn++) {
                if (speck(x, 20 + gn) > -0.05) {
                    var lean = 0.5 + speck(x, 40 + gn) * 0.7;
                    var glen = 3 + hash(Math.floor(x * 2), 30 + gn) * 8;
                    for (i = 0; i < glen; i += 0.5)
                        put(state, x + lean * i * i / glen, edge - i, FRONT, 0);
                }
            }
        }
    }
    fir(state, 9, 172, 50, FRONT, 0);
    fir(state, 20, 174, 25, FRONT, 0);
    fir(state, 224, 176, 30, FRONT, 0);
    driftwood(state, 30, 173, 40, 3.5, 0.09, FRONT);
    driftwood(state, 52, 172, 11, 1.5, -0.55, FRONT);
}

function buildForest(state) {
    var x, y, i, row;
    var horizon = 138;
    state.lanterns = [];
    state.chimneys = [];

    // Distant misty mountain ridges with a soft valley gap for sky HUD & sun/moon.
    for (x = 0; x < LW; x += 0.5) {
        var leftPeak = 92 + Math.abs(x - 42) * 0.42;
        var midDip = 109 + Math.sin((x - 110) * 0.06) * 5;
        var rightPeak = 89 + Math.abs(x - 196) * 0.36;
        var ridge1 = Math.min(leftPeak, midDip, rightPeak) + (noise(x / 6, 71) - 0.5) * 7 + (noise(x / 1.8, 72) - 0.5) * 2;
        var ridge2 = Math.min(104 + Math.abs(x - 26) * 0.25, 114 + Math.sin(x * 0.05) * 6, 102 + Math.abs(x - 210) * 0.25) + (noise(x / 4, 73) - 0.5) * 5;
        for (y = half(Math.max(ridge1, 74)); y < horizon; y += 0.5) {
            var slope = (x < 96 ? 0.82 : (x > 162 ? 0.44 : 0.62)) + (fbm(x / 7, y / 6) - 0.5) * 0.45 + (y - 108) * 0.008;
            put(state, x, y, FAR, slope);
            if (y > ridge2)
                put(state, x, y, FAR, 0.22 + (y - ridge2) * 0.01 + (noise(x / 2.2, y / 2.2) - 0.5) * 0.14);
        }
        // Midground forested valley hills
        var hillTop = 117 + 12 * Math.exp(-Math.pow((x - 114) / 50, 2)) + (noise(x / 8, 74) - 0.5) * 5;
        for (y = half(hillTop); y < 148; y += 0.5)
            put(state, x, y, HILL, 0.2 + (y - hillTop) * 0.012);
    }

    // Staggered distant conifer forest rows
    for (row = 0; row < 3; row++) {
        for (x = row * 1.4; x < LW; x += 4.2 - row * 0.3) {
            if (x > 106 && x < 126 && row === 2)
                continue;
            var hBase = 123 + 12 * Math.exp(-Math.pow((x - 114) / 48, 2)) + row * 5;
            var fH = 12 + hash(Math.floor(x * 2), 80 + row) * 14 + row * 2;
            fir(state, half(x + (hash(Math.floor(x), 85 + row) - 0.5) * 2), hBase + 4, fH, HILL, 0.68 - row * 0.18 + hash(Math.floor(x), 89 + row) * 0.14);
        }
    }

    // Mossy forest clearing & bank elevation
    for (x = 0; x < LW; x += 0.5) {
        var groundTop = 140 - 7 * smooth((x - 134) / 30) - 4 * smooth((68 - x) / 36) + (noise(x / 6, 91) - 0.5) * 2.5;
        for (y = half(groundTop); y < LH; y += 0.5) {
            var bankTone = 0.72 - (y - groundTop) * 0.012 + (noise(x / 4, y / 2.5) - 0.5) * 0.35 + speck(x, y) * 0.18;
            put(state, x, y, GRASS, bankTone);
        }
    }

    // Winding woodland stream widening into a reflective foreground pool
    for (y = 138; y < 174; y += 0.5) {
        var u = (y - 138) / 36;
        var streamCenter = 120 - u * 26 + Math.sin(u * 3.1) * 8;
        var streamHalf = 6 + u * 44 + u * u * 16 + (noise(y / 3.5, 92) - 0.5) * 4;
        var sx0 = half(Math.max(24, streamCenter - streamHalf));
        var sx1 = half(Math.min(182, streamCenter + streamHalf));
        for (x = sx0; x < sx1; x += 0.5) {
            if (x - sx0 < 2.2 || sx1 - x < 2.2) {
                put(state, x, y, ROCK, 0.25 + speck(x, y) * 0.22);
            } else {
                put(state, x, y, LAKE, 0);
            }
        }
    }

    // Mossy riverside boulders
    var boulders = [
        [98, 146, 3.5, 2.2], [132, 149, 4.2, 2.4], [74, 156, 5.2, 3.0],
        [146, 157, 4.5, 2.8], [58, 163, 4.0, 2.4], [156, 163, 5.5, 2.8],
        [44, 166, 3.8, 2.4]
    ];
    for (i = 0; i < boulders.length; i++) {
        var bx = boulders[i][0], by = boulders[i][1], brx = boulders[i][2], bry = boulders[i][3];
        for (y = by - bry; y <= by + bry; y += 0.5) {
            for (x = bx - brx; x <= bx + brx; x += 0.5) {
                var bd = Math.pow((x - bx) / brx, 2) + Math.pow((y - by) / bry, 2);
                if (bd < 1) {
                    var bt = 0.78 - (y - by) / bry * 0.35 - (x - bx) / brx * 0.2 + speck(x, y) * 0.16;
                    put(state, x, y, (y < by - bry * 0.35 && hash(Math.floor(x * 2), Math.floor(y * 2)) > 0.35) ? GRASS : ROCK, bt);
                }
            }
        }
    }

    // Stepping-stone path from cabin porch to bridge
    var stones = [[152, 144.5, 3], [146, 145, 2.6], [140, 144.5, 2.8], [134.5, 144, 2.5], [96, 146, 2.8], [89, 148.5, 2.6]];
    for (i = 0; i < stones.length; i++) {
        box(state, stones[i][0] - stones[i][2], stones[i][0] + stones[i][2], stones[i][1] - 1, stones[i][1] + 1, SAND, 0.72 + speck(i, 9) * 0.15);
    }

    // Arched wooden footbridge across the upper stream bend
    for (x = 99; x <= 135; x += 0.5) {
        var bu = (x - 117) / 18;
        var archY = 141.5 + bu * bu * 3.8;
        for (y = half(archY); y < archY + 3.2; y += 0.5) {
            if (y < archY + 1.2)
                put(state, x, y, WOOD, 0.78 - Math.abs(bu) * 0.18 + (fmodPos(x, 2) < 0.5 ? -0.18 : 0.06));
            else if (y < archY + 2.4)
                put(state, x, y, WOOD, 0.42 - Math.abs(bu) * 0.1);
            else
                put(state, x, y, WOOD, 0.12);
        }
        // Curved handrail bar
        put(state, x, half(archY - 4.2), WOOD, 0.75);
        put(state, x, half(archY - 3.7), WOOD, 0.25);
        // Railing posts
        if (Math.abs(fmodPos(x - 99, 9)) < 0.5) {
            for (y = half(archY - 5); y < archY + 0.5; y += 0.5) {
                put(state, x, y, WOOD, 0.85);
                put(state, x + 0.5, y, WOOD, 0.25);
            }
        }
    }
    // Bridge post lantern
    box(state, 129, 131, 134, 136, WOOD, 0.2);
    box(state, 129, 131, 136, 138, WINDOW, 0.05);
    state.lanterns.push({ lx: 130, ly: 137, radius: 13, phase: 1.7 });

    // Cozy timber cabin on right mossy knoll
    // Stone foundation
    box(state, 150, 196, 141, 146, ROCK, 0.45);
    for (x = 150; x < 196; x += 0.5) {
        for (y = 141; y < 146; y += 0.5)
            put(state, x, y, ROCK, 0.46 + masonry(x, y) - (y >= 145 ? 0.25 : 0));
    }
    // Chimney (behind roof slope, emits smoke puffs)
    for (x = 183; x < 189; x += 0.5) {
        for (y = 104; y < 126; y += 0.5)
            put(state, x, y, ROCK, (x < 184.5 ? 0.9 : (x < 187.5 ? 0.58 : 0.22)) + masonry(x, y) * 0.7);
    }
    box(state, 182, 190, 103.5, 105, ROCK, 0.82);
    box(state, 182, 190, 105, 105.5, ROCK, 0.14);
    state.chimneys.push({ lx: 186, ly: 103 });

    // Horizontal log cabin walls
    for (y = 126; y < 141.5; y += 0.5) {
        var logPhase = fmodPos(y, 2.5);
        var logShade = logPhase < 0.5 ? 0.16 : (logPhase < 1.2 ? 0.82 : 0.56);
        for (x = 155; x < 194; x += 0.5) {
            var sideLight = x < 168 ? 0.92 : (x < 186 ? 0.72 : 0.34);
            put(state, x, y, STONE, clamp(logShade * sideLight + speck(x, y) * 0.08, 0.08, 0.98));
        }
        // Interlocking corner log ends
        box(state, 154, 155.5, y, y + 0.5, WOOD, logPhase < 0.5 ? 0.15 : 0.78);
        box(state, 193.5, 195, y, y + 0.5, WOOD, logPhase < 0.5 ? 0.1 : 0.42);
    }

    // Steep shingled gable roof + left porch overhang
    for (y = 109; y < 127; y += 0.5) {
        var rw = 1.5 + (y - 109) * 1.38;
        var rx0 = half(Math.max(145, 174 - rw));
        var rx1 = half(Math.min(199, 174 + rw));
        for (x = rx0; x <= rx1; x += 0.5) {
            if (y < 110.2)
                put(state, x, y, ROOF, x < 174 ? 0.96 : 0.32);
            else if (x < rx0 + 1.5)
                put(state, x, y, ROOF, 0.95);
            else if (x > rx1 - 1.5)
                put(state, x, y, ROOF, 0.18);
            else
                shingles(state, x, y, 109, (x < 174 ? 0.86 : 0.46) - (y - 109) * 0.015);
        }
    }
    // Gable timber triangle face inside roof
    for (y = 113; y < 126; y += 0.5) {
        var gw = (y - 113) * 1.25;
        for (x = half(174 - gw); x <= half(174 + gw); x += 0.5) {
            if (x > 158 && x < 190) {
                var glp = fmodPos(y, 2.5);
                put(state, x, y, STONE, (glp < 0.5 ? 0.14 : 0.66) + speck(x, y) * 0.08);
            }
        }
    }
    // Eaves trim shadow
    box(state, 146, 198, 126.5, 127.5, ROOF, 0.08);

    // Cabin door & porch posts
    box(state, 158.5, 163, 132, 141.5, WOOD, 0.25);
    box(state, 159.5, 162, 133, 140.5, WOOD, 0.12);
    put(state, 161.5, 137, STONE, 0.98);
    // Porch roof deck + timber post + warm porch lantern
    box(state, 147, 156, 129, 130.5, ROOF, 0.52);
    box(state, 147, 156, 130.5, 131, ROOF, 0.1);
    box(state, 148, 149.5, 131, 142, WOOD, 0.55);
    box(state, 151, 152.5, 131, 133.5, WINDOW, 0.04);
    state.lanterns.push({ lx: 151.75, ly: 132.2, radius: 15, phase: 0.4 });

    // Glowing cabin windows with cross mullions
    box(state, 166.5, 173, 131, 137, ROOF, 0.12);
    box(state, 167.5, 172, 132, 136, WINDOW, 0.08);
    box(state, 169.5, 170, 132, 136, ROOF, 0.15);
    box(state, 167.5, 172, 133.8, 134.3, ROOF, 0.15);

    box(state, 178.5, 186, 131, 137, ROOF, 0.1);
    box(state, 179.5, 185, 132, 136, WINDOW, 0.12);
    box(state, 182, 182.5, 132, 136, ROOF, 0.12);
    box(state, 179.5, 185, 133.8, 134.3, ROOF, 0.12);

    // Attic gable window
    box(state, 171, 177, 118, 123, ROOF, 0.12);
    box(state, 172, 176, 119, 122, WINDOW, 0.15);
    box(state, 173.8, 174.3, 119, 122, ROOF, 0.12);

    // Hero tall pine trees left bank & behind/right of cabin
    var heroTrees = [
        [20, 146, 54, 0.72],
        [36, 143, 62, 0.84],
        [54, 144, 48, 0.65],
        [72, 143, 38, 0.56],
        [86, 142, 28, 0.62],
        [199, 142, 52, 0.52],
        [211, 144, 60, 0.42],
        [223, 145, 44, 0.36]
    ];
    for (i = 0; i < heroTrees.length; i++) {
        var tx = heroTrees[i][0], tb = heroTrees[i][1], th = heroTrees[i][2], tt = heroTrees[i][3];
        box(state, tx - 1, tx + 1, tb - th * 0.25, tb + 2, WOOD, tt * 0.55);
        fir(state, tx, tb - 2, th, GRASS, tt);
    }

    // Mossy fallen log on the left mossy shore
    driftwood(state, 54, 152, 26, 3.2, 0.08, WOOD);
    box(state, 58, 72, 150.5, 151.5, GRASS, 0.76);

    // Foreground silhouette bank, ferns, and framing firs
    for (x = 0; x < LW; x += 0.5) {
        var edge = LH - 14 * (1 - smooth(x / 66)) - 16 * smooth((x - 166) / 64) - 2 + noise(x / 2.2, 95);
        for (y = half(edge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
        if (x < 62 || x > 168) {
            for (var gn = 0; gn < 2; gn++) {
                if (speck(x, 25 + gn) > -0.05) {
                    var lean = (x < 115 ? 0.5 : -0.5) + speck(x, 45 + gn) * 0.6;
                    var glen = 3 + hash(Math.floor(x * 2), 35 + gn) * 9;
                    for (i = 0; i < glen; i += 0.5)
                        put(state, x + lean * i * i / glen, edge - i, FRONT, 0);
                }
            }
        }
    }
    fir(state, 6, 174, 52, FRONT, 0);
    fir(state, 18, 175, 34, FRONT, 0);
    fir(state, 28, 176, 18, FRONT, 0);
    fir(state, 214, 175, 30, FRONT, 0);
    fir(state, 224, 174, 48, FRONT, 0);
}

// Helper for Damascene perspective road edges (1-point perspective toward sabat arch).
function damascusRoadLeft(y) {
    return 97 - ((y - 124) / 57) * 65;
}

function damascusRoadRight(y) {
    return 133 + ((y - 124) / 57) * 65;
}

function drawAblaqWall(state, x0, x1, y0, y1, light, courseH, startY) {
    for (var y = half(y0); y < y1; y += 0.5) {
        var band = Math.floor((y - startY) / courseH);
        var isDark = (band & 1) === 1;
        var mortarY = Math.abs(fmodPos(y - startY, courseH)) < 0.5;
        for (var x = half(x0); x < x1; x += 0.5) {
            var blockX = x + ((band & 1) ? 3.5 : 0);
            var mortarX = Math.abs(fmodPos(blockX, 7)) < 0.5;
            var jitter = (hash(Math.floor(blockX / 7), band + 19) - 0.5) * 0.14;
            if (isDark)
                put(state, x, y, ROCK, clamp(light * 0.72 + (mortarY || mortarX ? -0.2 : 0.08) + jitter, 0.06, 0.88));
            else
                put(state, x, y, STONE, clamp(light + (mortarY || mortarX ? -0.22 : 0.06) + jitter, 0.1, 0.98));
        }
    }
}

function drawMashrabiya(state, x0, x1, y0, y1, litBase, faceSide) {
    var w = x1 - x0;
    // Timber corbel brackets beneath bay window
    var step = Math.max(4, w / 4);
    for (var bx = x0 + 1.5; bx < x1 - 1; bx += step) {
        for (var cy = 0; cy < 4.5; cy += 0.5) {
            var ext = (4.5 - cy) * 0.45;
            box(state, bx - 0.6, bx + 0.6, y1 + cy, y1 + cy + 0.5, WOOD, faceSide < 0 ? 0.55 : 0.22);
            if (cy < 2 && ext > 0)
                put(state, bx + (faceSide < 0 ? ext : -ext), y1 + cy, WOOD, 0.14);
        }
    }
    // Carved dark cedar frame
    box(state, x0 - 1, x1 + 1, y0 - 1.5, y0, ROOF, faceSide < 0 ? 0.86 : 0.38);
    box(state, x0 - 1, x1 + 1, y0, y0 + 0.5, ROOF, 0.08);
    box(state, x0, x1, y0 + 0.5, y1, ROOF, faceSide < 0 ? 0.68 : 0.32);
    box(state, x0, x1, y1 - 1.5, y1, ROOF, faceSide < 0 ? 0.46 : 0.16);
    // Warm glowing latticed panes
    var panes = w >= 22 ? 3 : 2;
    var gap = 2.0;
    var pw = (w - 3 - (panes - 1) * gap) / panes;
    for (var pi = 0; pi < panes; pi++) {
        var px0 = half(x0 + 1.5 + pi * (pw + gap));
        var px1 = half(px0 + pw);
        var py0 = half(y0 + 2);
        var py1 = half(y1 - 3.2);
        var wTone = litBase + hash(Math.floor(px0), Math.floor(py0)) * 0.18;
        for (var py = py0; py < py1; py += 0.5) {
            for (var px = px0; px < px1; px += 0.5)
                put(state, px, py, WINDOW, wTone);
        }
        // Crisp grid-safe lattice mullions drawn explicitly so every pane stays symmetric at 144x112
        var paneMidX = (px0 + px1) * 0.5;
        var paneMidY = (py0 + py1) * 0.5;
        box(state, paneMidX - 0.6, paneMidX + 0.6, py0, py1, ROOF, 0.16);
        box(state, px0, px1, paneMidY - 0.6, paneMidY + 0.6, ROOF, 0.16);
        box(state, px0, px1, py0 + 3.2, py0 + 4.1, ROOF, 0.22);
    }
    // Decorative lower carved wood panel line
    box(state, x0 + 1, x1 - 1, y1 - 2.5, y1 - 2, ROOF, faceSide < 0 ? 0.78 : 0.38);
}

function drawArchedDoor(state, cx, baseY, halfW, height, light) {
    var springY = baseY - height * 0.62;
    var archR = halfW;
    // Alternating ablaq arch voussoirs around the doorway
    var vy, vx;
    for (vy = half(springY - archR - 3); vy < baseY; vy += 0.5) {
        for (vx = half(cx - halfW - 3.5); vx <= half(cx + halfW + 3.5); vx += 0.5) {
            var dx = vx - cx;
            var insideDoor = false;
            var insideFrame = false;
            if (vy >= springY) {
                insideDoor = Math.abs(dx) < halfW;
                insideFrame = Math.abs(dx) < halfW + 3.2;
            } else {
                var r = Math.hypot(dx, (vy - springY) * 0.92);
                insideDoor = r < archR;
                insideFrame = r < archR + 3.2;
            }
            if (insideDoor) {
                // Carved cedar double door planks
                var plank = fmodPos(vx, 2.5) < 0.5 ? -0.1 : 0.04;
                var centerSeam = Math.abs(dx) < 0.5 ? -0.16 : 0;
                put(state, vx, vy, ROOF, clamp(0.28 + light * 0.16 + plank + centerSeam, 0.05, 0.62));
            } else if (insideFrame) {
                var isDark;
                if (vy < springY) {
                    var ang = Math.atan2(springY - vy, dx);
                    isDark = (Math.floor((ang + Math.PI) / 0.38) & 1) === 1;
                } else {
                    isDark = (Math.floor((vy - springY) / 3.2) & 1) === 1;
                }
                put(state, vx, vy, isDark ? ROCK : STONE, isDark ? light * 0.72 : clamp(light + 0.08, 0.2, 0.98));
            }
        }
    }
    // Tiny brass knocker glint
    put(state, cx - 2, baseY - height * 0.38, STONE, 0.98);
    put(state, cx + 2, baseY - height * 0.38, STONE, 0.98);
    // Worn stone doorstep plinths
    box(state, cx - halfW - 2, cx + halfW + 2, baseY - 1.5, baseY + 1, STONE, clamp(light * 0.9, 0.25, 0.92));
    box(state, cx - halfW - 2, cx + halfW + 2, baseY + 1, baseY + 2, ROCK, 0.22);
}

function drawJasmineCluster(state, x0, x1, y0, dropLen, seed) {
    var mid = (x0 + x1) * 0.5;
    var halfSpan = Math.max(1, (x1 - x0) * 0.5);
    for (var x = x0; x <= x1; x += 0.5) {
        var edgeFade = 1 - Math.pow((x - mid) / halfSpan, 2);
        if (edgeFade <= 0.05)
            continue;
        var archLift = Math.sin(((x - x0) / Math.max(1, x1 - x0)) * Math.PI * 2.3 + seed) * 2.5;
        var topY = y0 + archLift * 0.5 - edgeFade * 3.0;
        var strand = dropLen * edgeFade * (0.3 + 0.75 * hash(Math.floor(x * 1.5), seed));
        if (hash(Math.floor(x * 1.5), seed + 3) < 0.22)
            continue;
        for (var d = 0; d < strand; d += 0.5) {
            var sway = Math.sin(d * 0.32 + x * 0.38) * 1.4;
            var vx = half(x + sway);
            var vy = half(topY + d);
            // Soft dark foliage shadow directly underneath tip
            if (d > strand - 2.0 && hash(Math.floor(vx * 2), Math.floor(vy * 2)) > 0.35) {
                put(state, vx, vy, GRASS, 0.18);
                continue;
            }
            var flower = hash(Math.floor(vx * 2), Math.floor(vy * 2) + seed) > 0.89;
            if (flower)
                put(state, vx, vy, STONE, 0.99);
            else
                put(state, vx, vy, GRASS, clamp(0.32 + (1 - d / strand) * 0.52 + speck(vx, vy) * 0.22, 0.18, 0.95));
        }
    }
}

function buildDamascus(state) {
    var x, y, i;
    state.lanterns = [];
    state.chimneys = [];

    // Distant Mount Qasioun ridge visible in the center sky opening
    for (x = 58; x < 172; x += 0.5) {
        var qTop = 96 + 4 * Math.sin((x - 108) * 0.05) + (noise(x / 10, 121) - 0.5) * 6;
        for (y = half(qTop); y < 126; y += 0.5)
            put(state, x, y, FAR, 0.56 - (y - qTop) * 0.008 + (noise(x / 3.5, y / 3.5) - 0.5) * 0.24);
    }

    // Old Damascus rooftops behind the sabat arch
    box(state, 82, 108, 98, 120, STONE, 0.66);
    box(state, 122, 150, 96, 120, STONE, 0.5);

    // Classic rounded mosque dome rising unmistakably beside the minaret above the sabat roof
    for (y = 81; y < 95.5; y += 0.5) {
        var dy = (95.5 - y) / 14.5;
        var dr = Math.sqrt(Math.max(0, 1 - dy * dy)) * 10.5;
        for (x = half(133 - dr); x <= half(133 + dr); x += 0.5) {
            var du = (x - (133 - dr)) / Math.max(1, 2 * dr);
            put(state, x, y, STONE, clamp(0.96 - du * 0.68 + speck(x, y) * 0.08, 0.18, 0.98));
        }
    }
    box(state, 132.5, 133.5, 76.5, 81.5, STONE, 0.96);
    put(state, 132, 78, STONE, 0.96);
    // Dome window drum
    box(state, 122.5, 143.5, 95, 99, STONE, 0.62);
    for (x = 124.5; x <= 140.5; x += 3.5)
        drawWindow(state, x, 96.2, 1.2, 2.0);

    // Umayyad-style square stone minaret rising cleanly in center sky gap
    var mx0 = 107, mx1 = 119;
    for (y = 76; y < 102; y += 0.5) {
        var mBand = Math.floor((y - 76) / 4);
        var mDark = (mBand & 1) === 1;
        for (x = mx0; x <= mx1; x += 0.5) {
            var mu = (x - mx0) / (mx1 - mx0);
            var mt = clamp(0.95 - mu * 0.64 + masonry(x, y) * 0.5, 0.15, 0.98);
            put(state, x, y, mDark ? ROCK : STONE, mDark ? mt * 0.72 : mt);
        }
    }
    // Minaret arched gallery windows
    drawWindow(state, 110.5, 82, 1.8, 4.2);
    drawWindow(state, 114.5, 82, 1.8, 4.2);
    drawWindow(state, 112.5, 91, 1.8, 3.6);
    // Projecting corbeled shurfa balcony
    box(state, 104, 122, 73, 76, STONE, 0.8);
    box(state, 104, 122, 76, 77, ROCK, 0.25);
    box(state, 105, 121, 72.5, 73, STONE, 0.96);
    // Upper lantern drum
    for (y = 64; y < 73; y += 0.5) {
        for (x = 109; x <= 117; x += 0.5) {
            var lu = (x - 109) / 8;
            put(state, x, y, STONE, 0.94 - lu * 0.58);
        }
    }
    drawWindow(state, 112, 66.5, 2, 3.5);
    // Slender cupola & crescent finial
    for (y = 58.5; y < 64; y += 0.5) {
        var cy = (64 - y) / 5.5;
        var cr = Math.sqrt(Math.max(0, 1 - cy * cy)) * 4.5;
        for (x = half(113 - cr); x <= half(113 + cr); x += 0.5)
            put(state, x, y, ROOF, x < 113 ? 0.85 : 0.28);
    }
    box(state, 112.5, 113.5, 54, 59, STONE, 0.98);
    put(state, 112, 55.5, STONE, 0.96);

    // Perspective cobblestone alleyway road
    for (y = 124; y < LH; y += 0.5) {
        var rL = damascusRoadLeft(y);
        var rR = damascusRoadRight(y);
        var perspRow = Math.floor(1450 / Math.max(16, y - 101));
        var rowFrac = fmodPos(1450 / Math.max(16, y - 101), 1);
        var isSeamY = rowFrac < 0.16;
        var rowW = rR - rL;
        var tiles = 8;
        for (x = half(rL); x <= half(rR); x += 0.5) {
            var u = (x - rL) / Math.max(1, rowW);
            // Side curbs / shadowed stone drainage gutters
            if (x - rL < 3.2 || rR - x < 3.2) {
                put(state, x, y, ROCK, 0.28 + (x < 115 ? 0.18 : 0.0) + speck(x, y) * 0.1);
                continue;
            }
            var staggered = u * tiles + ((perspRow & 1) ? 0.5 : 0);
            var colIdx = Math.floor(staggered);
            var isSeamX = fmodPos(staggered, 1) < 0.12;
            var crown = 1 - Math.abs(u - 0.52) * 0.9;
            var cobbleJitter = (hash(colIdx, perspRow + 300) - 0.5) * 0.22;
            var baseTone = 0.42 + crown * 0.26 + cobbleJitter + speck(x, y) * 0.08;
            if (isSeamY || isSeamX)
                baseTone *= 0.48;
            if (y < 131)
                baseTone *= 0.72 + (y - 124) * 0.04;
            put(state, x, y, SAND, clamp(baseTone, 0.12, 0.92));
        }
    }

    // Overhanging stone Sabat / Qantara archway spanning the alley
    drawAblaqWall(state, 82, 148, 98, 126, 0.72, 3.5, 98);
    // Cut vaulted archway opening looking through to sunlit far lane
    for (y = 112; y < 127; y += 0.5) {
        var archHalf = y < 121 ? Math.sqrt(Math.max(0, 1 - Math.pow((121 - y) / 9.5, 2))) * 15 : 15;
        for (x = half(115 - archHalf); x <= half(115 + archHalf); x += 0.5) {
            if (y < 124)
                put(state, x, y, FAR, 0.34 - (124 - y) * 0.012);
            else
                put(state, x, y, SAND, 0.65);
        }
        put(state, half(115 - archHalf - 0.5), y, ROCK, 0.2);
        put(state, half(115 - archHalf - 1.0), y, ROCK, 0.32);
        put(state, half(115 + archHalf + 0.5), y, ROCK, 0.15);
        put(state, half(115 + archHalf + 1.0), y, ROCK, 0.24);
    }
    // Sabat parapet cornice & small arched upper windows
    box(state, 80, 150, 96.5, 98, STONE, 0.92);
    box(state, 80, 150, 98, 98.8, ROCK, 0.25);
    box(state, 98, 106, 101.5, 108.5, ROOF, 0.15);
    box(state, 99, 105, 102.5, 107.5, WINDOW, 0.08);
    box(state, 124, 132, 101.5, 108.5, ROOF, 0.12);
    box(state, 125, 131, 102.5, 107.5, WINDOW, 0.12);

    // Center hanging fanoos lantern suspended under the sabat arch
    box(state, 114.5, 115.5, 112, 116.5, ROCK, 0.1);
    box(state, 113.5, 116.5, 116.5, 119.5, WINDOW, 0.03);
    box(state, 113, 117, 116, 116.5, ROCK, 0.15);
    box(state, 113, 117, 119.5, 120, ROCK, 0.15);
    state.lanterns.push({ lx: 115, ly: 118, radius: 18, phase: 0.2 });

    // Flanking Old Damascus Ablaq houses with terraced stepped Bayt Arabi rooflines
    // Left wall (sunlit warm face)
    for (x = 0; x < 97; x += 0.5) {
        var leftRoof = x < 24 ? 54 : (x < 48 ? 64 : (x < 70 ? 78 : (x < 84 ? 89 : 95)));
        var leftBase = x < 32 ? LH : Math.min(LH, 124 + ((97 - x) / 65) * 57);
        var lLight = x < 48 ? 0.9 : (x < 70 ? 0.8 : 0.7);
        // Subtle vertical wall seam between terraced house blocks
        var lSeam = (Math.abs(x - 24) < 0.6 || Math.abs(x - 48) < 0.6 || Math.abs(x - 70) < 0.6 || Math.abs(x - 84) < 0.6);
        for (y = half(leftRoof); y < Math.min(leftBase, 118); y += 0.5) {
            put(state, x, y, STONE, clamp(lLight + (lSeam ? -0.18 : 0) - (y - leftRoof) * 0.002 + (noise(x / 5, y / 5) - 0.5) * 0.14, 0.22, 0.98));
        }
        for (y = 118; y < leftBase; y += 0.5) {
            var lb = Math.floor((y - 118) / 3.8);
            var lDark = (lb & 1) === 1;
            var lMortar = Math.abs(fmodPos(y - 118, 3.8)) < 0.5 || Math.abs(fmodPos(x + (lb & 1 ? 3.5 : 0), 7)) < 0.5;
            if (lDark)
                put(state, x, y, ROCK, clamp(lLight * 0.68 + (lMortar ? -0.18 : 0.05) + speck(x, y) * 0.06, 0.1, 0.78));
            else
                put(state, x, y, STONE, clamp(lLight * 0.96 + (lMortar ? -0.2 : 0.05) + speck(x, y) * 0.06, 0.2, 0.98));
        }
        box(state, x, x + 0.5, half(leftRoof) - 1, half(leftRoof) + 0.5, STONE, 0.96);
        box(state, x, x + 0.5, half(leftRoof) + 0.5, half(leftRoof) + 1.5, ROCK, 0.34);
    }

    // Right wall (cool shaded terraced face)
    for (x = 133; x < LW; x += 0.5) {
        var rightRoof = x > 206 ? 52 : (x > 180 ? 63 : (x > 158 ? 77 : (x > 146 ? 88 : 95)));
        var rightBase = x > 198 ? LH : Math.min(LH, 124 + ((x - 133) / 65) * 57);
        var rLight = x > 180 ? 0.52 : (x > 158 ? 0.45 : 0.39);
        var rSeam = (Math.abs(x - 206) < 0.6 || Math.abs(x - 180) < 0.6 || Math.abs(x - 158) < 0.6 || Math.abs(x - 146) < 0.6);
        for (y = half(rightRoof); y < Math.min(rightBase, 118); y += 0.5) {
            put(state, x, y, STONE, clamp(rLight + (rSeam ? -0.12 : 0) - (y - rightRoof) * 0.002 + (noise(x / 5, y / 5 + 11) - 0.5) * 0.14, 0.14, 0.72));
        }
        for (y = 118; y < rightBase; y += 0.5) {
            var rb = Math.floor((y - 118) / 3.8);
            var rDark = (rb & 1) === 1;
            var rMortar = Math.abs(fmodPos(y - 118, 3.8)) < 0.5 || Math.abs(fmodPos(x + (rb & 1 ? 3.5 : 0), 7)) < 0.5;
            if (rDark)
                put(state, x, y, ROCK, clamp(rLight * 0.62 + (rMortar ? -0.14 : 0.05) + speck(x, y) * 0.06, 0.06, 0.55));
            else
                put(state, x, y, STONE, clamp(rLight * 1.02 + (rMortar ? -0.16 : 0.06) + speck(x, y) * 0.06, 0.15, 0.76));
        }
        box(state, x, x + 0.5, half(rightRoof) - 1, half(rightRoof) + 0.5, STONE, 0.72);
        box(state, x, x + 0.5, half(rightRoof) + 0.5, half(rightRoof) + 1.5, ROCK, 0.18);
    }

    // Small high parapet windows on the upper house blocks for lively Damascene detail
    drawWindow(state, 9, 68, 3, 5.5);
    drawWindow(state, 16, 68, 3, 5.5);
    drawWindow(state, 212, 65, 3, 5.5);
    drawWindow(state, 219, 65, 3, 5.5);

    // Carved wooden Mashrabiya bay windows projecting over the alley
    drawMashrabiya(state, 14, 44, 83, 112, 0.1, -1);
    drawMashrabiya(state, 54, 76, 94, 114, 0.16, -1);
    drawMashrabiya(state, 184, 216, 82, 111, 0.06, 1);
    drawMashrabiya(state, 152, 174, 93, 113, 0.14, 1);

    // Arched wooden doorways with alternating ablaq voussoirs anchored right on road curb
    drawArchedDoor(state, 22, 176, 10, 32, 0.86);
    drawArchedDoor(state, 64, 151, 6.2, 21, 0.74);
    drawArchedDoor(state, 200, 174, 9.5, 29, 0.48);
    drawArchedDoor(state, 162, 149, 6.2, 20, 0.42);

    // Organic cascading Damascene jasmine vines (Yasmin Al-Sham) with crisp white blossoms
    drawJasmineCluster(state, 148, 186, 114, 24, 511);
    drawJasmineCluster(state, 42, 60, 116, 16, 523);

    // Terracotta-potted olive/citrus tree beside left foreground doorway
    box(state, 37, 45, 166, 172, ROOF, 0.72);
    box(state, 36, 46, 165, 166.5, ROOF, 0.88);
    box(state, 40.5, 41.5, 158, 165, WOOD, 0.48);
    for (y = 150; y < 159.5; y += 0.5) {
        for (x = 34.5; x < 47.5; x += 0.5) {
            var pd = Math.hypot((x - 41) / 5.8, (y - 155) / 4.4);
            if (pd < 1)
                put(state, x, y, GRASS, clamp(0.86 - (y - 150) * 0.08 + speck(x, y) * 0.25, 0.3, 0.96));
        }
    }

    // Wall-mounted wrought-iron hanging fanoos lanterns along both alley sides
    var wallLanterns = [
        { lx: 46, ly: 132, armX: 39, radius: 18, phase: 0.9 },
        { lx: 82, ly: 122, armX: 77, radius: 14, phase: 2.1 },
        { lx: 148, ly: 122, armX: 153, radius: 14, phase: 3.4 },
        { lx: 182, ly: 131, armX: 189, radius: 18, phase: 4.6 }
    ];
    for (i = 0; i < wallLanterns.length; i++) {
        var wl = wallLanterns[i];
        var ax0 = Math.min(wl.armX, wl.lx);
        var ax1 = Math.max(wl.armX, wl.lx);
        box(state, ax0, ax1, wl.ly - 3.2, wl.ly - 2.6, ROCK, 0.12);
        box(state, wl.lx - 1.5, wl.lx + 1.5, wl.ly - 2.5, wl.ly - 2.0, ROCK, 0.12);
        box(state, wl.lx - 1.2, wl.lx + 1.2, wl.ly - 2.0, wl.ly + 1.2, WINDOW, 0.04);
        box(state, wl.lx - 1.5, wl.lx + 1.5, wl.ly + 1.2, wl.ly + 1.8, ROCK, 0.12);
        state.lanterns.push({ lx: wl.lx, ly: wl.ly - 0.2, radius: wl.radius, phase: wl.phase });
    }

    // Low foreground dark stone sill tapering gently into bottom corners (full-bleed walls above!)
    for (x = 0; x < LW; x += 0.5) {
        var fEdge = LH - 1.8 - 8 * Math.pow(Math.max(0, 1 - x / 22), 1.7) - 8 * Math.pow(Math.max(0, 1 - (LW - x) / 22), 1.7);
        for (y = half(fEdge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
    }
}

function drawNaranjTree(state, cx, baseY, canopyCY, seed) {
    var x, y;
    // Low carved square marble planter
    box(state, cx - 10, cx + 10, baseY - 2, baseY + 4, STONE, 0.82);
    box(state, cx - 11, cx + 11, baseY - 3, baseY - 1.5, STONE, 0.96);
    box(state, cx - 10, cx + 10, baseY + 3.5, baseY + 5, ROCK, 0.24);
    box(state, cx - 8.5, cx + 8.5, baseY - 2.5, baseY - 1.5, ROCK, 0.22);
    // Gnarled woody trunk & twin upper branches
    box(state, cx - 1.8, cx + 1.8, canopyCY + 8, baseY - 1.5, WOOD, 0.52);
    box(state, cx + 0.5, cx + 1.8, canopyCY + 8, baseY - 1.5, WOOD, 0.22);
    box(state, cx - 3.5, cx - 1.5, canopyCY + 5, canopyCY + 10, WOOD, 0.44);
    box(state, cx + 1.5, cx + 3.5, canopyCY + 4, canopyCY + 10, WOOD, 0.24);
    // Dense layered citrus canopy with top-left sunlit depth
    var lobes = [
        [cx, canopyCY, 16, 12.5],
        [cx - 9, canopyCY + 3, 10.5, 9.5],
        [cx + 9, canopyCY + 3, 10.5, 9.5],
        [cx - 4, canopyCY - 5, 11, 9],
        [cx + 5, canopyCY - 4, 10, 8.5]
    ];
    for (var li = 0; li < lobes.length; li++) {
        var lx = lobes[li][0], ly = lobes[li][1], rx = lobes[li][2], ry = lobes[li][3];
        for (y = half(ly - ry); y <= half(ly + ry); y += 0.5) {
            for (x = half(lx - rx); x <= half(lx + rx); x += 0.5) {
                var d = Math.hypot((x - lx) / rx, (y - ly) / ry);
                if (d < 1.0 - (speck(x, y) + 0.5) * 0.12) {
                    var light = 0.78 - (y - (canopyCY - 12)) * 0.022 - (x - (cx - 12)) * 0.01 + speck(x, y) * 0.24;
                    put(state, x, y, GRASS, clamp(light, 0.18, 0.96));
                }
            }
        }
    }
    // Register deterministic bright bitter-orange (naranj) fruits over the canopy
    var offsets = [
        [-11, 2], [-7, -5], [-4, 4], [1, -8], [5, -1], [10, 3],
        [12, -3], [-2, 1], [6, 7], [-9, 8], [1, 6], [8, -6]
    ];
    for (var fi = 0; fi < offsets.length; fi++) {
        if (hash(fi, seed) > 0.15) {
            state.fruits.push({
                lx: cx + offsets[fi][0] + (hash(fi, seed + 5) - 0.5) * 2.0,
                ly: canopyCY + offsets[fi][1] + (hash(fi, seed + 9) - 0.5) * 1.5
            });
        }
    }
}

function drawCypress(state, cx, baseY, height, light) {
    for (var y = baseY - height; y < baseY; y += 0.5) {
        var u = (y - (baseY - height)) / height;
        var w = Math.sin(Math.pow(u, 0.65) * Math.PI * 0.92) * 5.2 + 0.5;
        for (var x = half(cx - w); x <= half(cx + w); x += 0.5) {
            var side = (x - (cx - w)) / Math.max(1, 2 * w);
            put(state, x, y, GRASS, clamp(light * (0.95 - side * 0.55) + speck(x, y) * 0.2, 0.12, 0.85));
        }
    }
}

function buildDamascusHouse(state) {
    var x, y, i;
    state.lanterns = [];
    state.chimneys = [];
    state.fountains = [];
    state.fruits = [];

    // Soft distant Mount Qasioun ridge visible behind courtyard roofs
    for (x = 50; x < 180; x += 0.5) {
        var qTop = 68 + 6 * Math.cos((x - 115) * 0.032) + (noise(x / 12, 141) - 0.5) * 5;
        for (y = half(qTop); y < 100; y += 0.5)
            put(state, x, y, FAR, 0.58 - (y - qTop) * 0.008 + (noise(x / 4, y / 4) - 0.5) * 0.2);
    }

    // Slender Mediterranean cypress tips rising gracefully behind the courtyard walls
    drawCypress(state, 70, 96, 38, 0.54);
    drawCypress(state, 160, 94, 42, 0.44);

    // Checkered Ablaq marble courtyard floor (perspective-foreshortened limestone & basalt tiles)
    for (y = 136; y < LH; y += 0.5) {
        var depth = 1350 / Math.max(14, y - 102);
        var tileRow = Math.floor(depth);
        var rowW = 72 + ((y - 136) / 45) * 140;
        for (x = 0; x < LW; x += 0.5) {
            var u = (x - 115) / Math.max(1, rowW);
            var tileCol = Math.floor(u * 10);
            var isDark = ((tileRow + tileCol) & 1) === 1;
            var seamY = fmodPos(depth, 1) < 0.1;
            var seamX = fmodPos(u * 10, 1) < 0.08;
            var shade = 0.72 + (y - 136) * 0.004 - Math.abs(x - 115) * 0.002 + speck(x, y) * 0.06;
            if (isDark)
                put(state, x, y, ROCK, clamp(shade * 0.42 + (seamX || seamY ? -0.1 : 0), 0.1, 0.55));
            else
                put(state, x, y, SAND, clamp(shade * 0.94 + (seamX || seamY ? -0.18 : 0), 0.22, 0.96));
        }
    }

    // Grand Central Iwan (tall pointed-arch open reception hall)
    drawAblaqWall(state, 72, 158, 72, 138, 0.84, 3.8, 72);
    // Stepped stone cornice parapet above Iwan
    box(state, 70, 160, 70, 72, STONE, 0.96);
    box(state, 70, 160, 72, 73, ROCK, 0.28);

    // Tall pointed Damascene arch opening (center x=115, width 52, spring y=107, crown y=82)
    var iCX = 115, iHalfW = 26, iSpringY = 107, iCrownY = 82;
    for (y = iCrownY - 4; y < 137; y += 0.5) {
        for (x = iCX - iHalfW - 4.5; x <= iCX + iHalfW + 4.5; x += 0.5) {
            var dx = Math.abs(x - iCX);
            var inArch = false;
            var inVoussoir = false;
            if (y >= iSpringY) {
                inArch = dx < iHalfW;
                inVoussoir = dx < iHalfW + 4.2;
            } else {
                var uA = Math.max(0, (iSpringY - y) / (iSpringY - iCrownY));
                var archW = iHalfW * Math.pow(Math.max(0, 1 - Math.pow(uA, 1.55)), 0.72);
                inArch = dx < archW;
                inVoussoir = dx < archW + 4.2 && y >= iCrownY - 3.5;
            }
            if (inArch) {
                // Deeply shaded vaulted interior (warm dark limestone back wall)
                var depthFade = (y < iSpringY) ? 0.16 + (y - iCrownY) * 0.005 : 0.26;
                var backDark = dx > iHalfW - 4.5 ? 0.68 : 1.0;
                put(state, x, y, ROCK, clamp(depthFade * backDark + masonry(x, y) * 0.25, 0.08, 0.42));
            } else if (inVoussoir) {
                var isBandDark;
                if (y < iSpringY) {
                    var ang = Math.atan2(iSpringY - y, x - iCX);
                    isBandDark = (Math.floor((ang + Math.PI) / 0.22) & 1) === 1;
                } else {
                    isBandDark = (Math.floor((y - iSpringY) / 3.8) & 1) === 1;
                }
                put(state, x, y, isBandDark ? ROCK : STONE, isBandDark ? 0.28 : 0.94);
            }
        }
    }

    // 3 tall arched Qamariya stained-glass windows inside the shaded Iwan back wall
    var qamX = [99, 115, 131];
    for (i = 0; i < qamX.length; i++) {
        var qx = qamX[i];
        box(state, qx - 4.5, qx + 4.5, 108, 122, ROOF, 0.18);
        box(state, qx - 3.5, qx + 3.5, 109, 121, WINDOW, 0.07 + i * 0.04);
        // Decorative arched crown above qamariya
        for (y = 104; y < 109; y += 0.5) {
            var qw = Math.sqrt(Math.max(0, 1 - Math.pow((109 - y) / 5.2, 2))) * 3.8;
            box(state, qx - qw, qx + qw, y, y + 0.5, WINDOW, 0.1 + i * 0.03);
        }
        // Subtle window lattice cross
        box(state, qx - 0.3, qx + 0.3, 106, 121, ROOF, 0.16);
        box(state, qx - 3.5, qx + 3.5, 115, 115.6, ROOF, 0.16);
    }

    // Low cushioned crimson-cedar Diwan sofa along the Iwan back wall
    box(state, 92, 138, 127, 132.5, ROOF, 0.72);
    box(state, 92, 138, 127, 128, ROOF, 0.9);
    box(state, 92, 138, 132.5, 136, WOOD, 0.28);
    // Bolster cushions at ends
    box(state, 93, 98, 124.5, 127.5, ROOF, 0.85);
    box(state, 132, 137, 124.5, 127.5, ROOF, 0.62);

    // Grand hanging brass fanoos chandelier inside the Iwan arch
    box(state, 114.5, 115.5, 83, 95.5, ROCK, 0.12);
    box(state, 112.5, 117.5, 95.5, 96.5, ROCK, 0.18);
    box(state, 113, 117, 96.5, 101, WINDOW, 0.03);
    box(state, 112, 118, 101, 102, ROCK, 0.18);
    state.lanterns.push({ lx: 115, ly: 98.8, radius: 22, phase: 0.3 });

    // Two broad marble steps descending from the Iwan to the courtyard
    box(state, 84, 146, 136, 138, STONE, 0.94);
    box(state, 84, 146, 138, 138.8, ROCK, 0.26);
    box(state, 80, 150, 138.8, 140.8, STONE, 0.86);
    box(state, 80, 150, 140.8, 141.6, ROCK, 0.22);

    // Flanking 2-story courtyard wings (sunlit LEFT wing, cool shaded RIGHT wing)
    // Left wing
    drawAblaqWall(state, 0, 74, 106, 146, 0.88, 3.8, 106);
    for (x = 0; x < 74; x += 0.5) {
        var lTop = x < 34 ? 62 : 70;
        for (y = half(lTop); y < 106; y += 0.5)
            put(state, x, y, STONE, clamp(0.92 - (y - lTop) * 0.003 + (noise(x / 5, y / 5) - 0.5) * 0.12, 0.35, 0.98));
        box(state, x, x + 0.5, lTop - 1.5, lTop, STONE, 0.98);
        box(state, x, x + 0.5, lTop, lTop + 1, ROCK, 0.32);
    }
    // Right wing
    drawAblaqWall(state, 156, LW, 106, 146, 0.52, 3.8, 106);
    for (x = 156; x < LW; x += 0.5) {
        var rTop = x > 196 ? 61 : 69;
        for (y = half(rTop); y < 106; y += 0.5)
            put(state, x, y, STONE, clamp(0.56 - (y - rTop) * 0.002 + (noise(x / 5, y / 5 + 9) - 0.5) * 0.12, 0.2, 0.78));
        box(state, x, x + 0.5, rTop - 1.5, rTop, STONE, 0.76);
        box(state, x, x + 0.5, rTop, rTop + 1, ROCK, 0.18);
    }

    // Upper carved wooden Mashrabiya galleries on both wings
    drawMashrabiya(state, 10, 58, 76, 102, 0.1, -1);
    drawMashrabiya(state, 172, 220, 75, 101, 0.06, 1);

    // Lower courtyard arched cedar doors & warm windows
    drawArchedDoor(state, 22, 146, 8, 28, 0.88);
    drawArchedDoor(state, 208, 146, 8, 28, 0.48);
    box(state, 50, 62, 118, 130, ROOF, 0.16);
    box(state, 51, 61, 119, 129, WINDOW, 0.12);
    box(state, 168, 180, 118, 130, ROOF, 0.12);
    box(state, 169, 179, 119, 129, WINDOW, 0.14);

    // Cascading Damascene jasmine vines climbing beside the Iwan arch
    drawJasmineCluster(state, 66, 86, 98, 26, 701);
    drawJasmineCluster(state, 144, 164, 98, 28, 709);

    // Courtyard wall lanterns flanking the Iwan
    var wingLanterns = [
        { lx: 69, ly: 114, radius: 14, phase: 1.5 },
        { lx: 161, ly: 114, radius: 14, phase: 2.8 },
        { lx: 8, ly: 120, radius: 13, phase: 4.1 },
        { lx: 222, ly: 120, radius: 13, phase: 5.2 }
    ];
    for (i = 0; i < wingLanterns.length; i++) {
        var fl = wingLanterns[i];
        box(state, fl.lx - 1.5, fl.lx + 1.5, fl.ly - 2.4, fl.ly - 1.8, ROCK, 0.12);
        box(state, fl.lx - 1.2, fl.lx + 1.2, fl.ly - 1.8, fl.ly + 1.2, WINDOW, 0.04);
        box(state, fl.lx - 1.5, fl.lx + 1.5, fl.ly + 1.2, fl.ly + 1.8, ROCK, 0.12);
        state.lanterns.push(fl);
    }

    // Centerpiece Octagonal Marble Fountain (Bahra) with shimmering water basin
    var fCX = 115, fCY = 158, fRX = 34, fRY = 13;
    for (y = half(fCY - fRY - 3); y <= half(fCY + fRY + 4); y += 0.5) {
        for (x = half(fCX - fRX - 3); x <= half(fCX + fRX + 3); x += 0.5) {
            var ndx = Math.abs(x - fCX) / fRX;
            var ndy = Math.abs(y - fCY) / fRY;
            // Octagonal distance norm
            var octOut = Math.max(ndx, ndy, (ndx + ndy) * 0.72);
            var octIn = Math.max(Math.abs(x - fCX) / (fRX - 4.5), Math.abs(y - fCY) / (fRY - 3.0), (Math.abs(x - fCX) / (fRX - 4.5) + Math.abs(y - fCY) / (fRY - 3.0)) * 0.72);
            if (octIn < 1.0) {
                put(state, x, y, LAKE, 0);
            } else if (octOut <= 1.08) {
                // Carved ablaq marble octagonal rim with bright top lip & shadow edge
                var isRimDark = ((Math.floor((x + 12) / 6) + Math.floor((y + 4) / 4)) & 1) === 1;
                if (y > fCY + fRY - 2.0 && octOut > 0.94)
                    put(state, x, y, isRimDark ? ROCK : STONE, isRimDark ? 0.22 : 0.62);
                else if (y < fCY - fRY + 2.0)
                    put(state, x, y, STONE, 0.96);
                else
                    put(state, x, y, isRimDark ? ROCK : STONE, isRimDark ? 0.34 : 0.9);
            } else if (octOut <= 1.18 && y >= fCY - 1) {
                // Ground drop shadow under front octagonal rim
                put(state, x, y, ROCK, 0.14);
            }
        }
    }
    // Carved central marble water spout pedestal
    box(state, 112.5, 117.5, 152, 159.5, STONE, 0.88);
    box(state, 115.5, 117.5, 152, 159.5, STONE, 0.45);
    box(state, 111.5, 118.5, 151, 152.5, STONE, 0.98);
    box(state, 113.5, 116.5, 149.5, 151, STONE, 0.92);
    state.fountains.push({ lx: 115, ly: 149.2 });

    // Flanking bitter-orange (Naranj) courtyard trees in marble planters
    drawNaranjTree(state, 42, 160, 128, 811);
    drawNaranjTree(state, 188, 160, 128, 823);

    // Subtle low foreground corner sill tapering smoothly into the bottom forecast strip
    for (x = 0; x < LW; x += 0.5) {
        var fEdge = LH - 1.8 - 7 * Math.pow(Math.max(0, 1 - x / 20), 1.6) - 7 * Math.pow(Math.max(0, 1 - (LW - x) / 20), 1.6);
        for (y = half(fEdge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
    }
}

function drawSakuraCanopy(state, lobes, seed) {
    for (var li = 0; li < lobes.length; li++) {
        var lx = lobes[li][0], ly = lobes[li][1], rx = lobes[li][2], ry = lobes[li][3];
        for (var y = half(ly - ry); y <= half(ly + ry); y += 0.5) {
            for (var x = half(lx - rx); x <= half(lx + rx); x += 0.5) {
                var d = Math.hypot((x - lx) / rx, (y - ly) / ry);
                if (d < 1.0 - (speck(x, y) + 0.45) * 0.14) {
                    var light = 0.84 - (y - (ly - ry)) / Math.max(1, 2 * ry) * 0.56 - (x - (lx - rx)) / Math.max(1, 2 * rx) * 0.14 + speck(x, y) * 0.22;
                    put(state, x, y, GRASS, clamp(light, 0.18, 0.98));
                }
            }
        }
    }
    // Crisp dark cherry twigs peeking lightly under lower blossoms
    for (var bi = 0; bi < lobes.length; bi++) {
        var bx = lobes[bi][0], by = lobes[bi][1] + lobes[bi][3] * 0.65;
        if (hash(bi, seed) > 0.45)
            box(state, bx - 0.5, bx + 0.5, by - 1.5, by + 2.5, ROCK, 0.24);
    }
}

function drawToroLantern(state, cx, baseY) {
    // Base pedestal & post
    box(state, cx - 3.5, cx + 3.5, baseY - 2, baseY, STONE, 0.68);
    box(state, cx - 2.0, cx + 2.0, baseY - 9, baseY - 2, STONE, 0.62);
    box(state, cx + 0.3, cx + 2.0, baseY - 9, baseY - 2, STONE, 0.28);
    // Platform & glowing firebox
    box(state, cx - 3.8, cx + 3.8, baseY - 10.5, baseY - 9, STONE, 0.88);
    box(state, cx - 2.4, cx + 2.4, baseY - 14.5, baseY - 10.5, WINDOW, 0.04);
    box(state, cx - 2.8, cx - 2.0, baseY - 14.5, baseY - 10.5, ROCK, 0.24);
    box(state, cx + 2.0, cx + 2.8, baseY - 14.5, baseY - 10.5, ROCK, 0.16);
    // Curved flared pagoda stone roof cap
    box(state, cx - 5.2, cx + 5.2, baseY - 16, baseY - 14.5, STONE, 0.86);
    box(state, cx - 5.2, cx + 5.2, baseY - 14.8, baseY - 14.3, ROCK, 0.22);
    box(state, cx - 3.5, cx + 3.5, baseY - 17.5, baseY - 16, STONE, 0.72);
    box(state, cx - 1.2, cx + 1.2, baseY - 19, baseY - 17.5, STONE, 0.94);
    state.lanterns.push({ lx: cx, ly: baseY - 12.5, radius: 14, phase: cx * 0.13 });
}

function buildKyoto(state) {
    var x, y, i, row;
    state.lanterns = [];
    state.chimneys = [];
    state.fountains = [];
    state.fruits = [];

    // Distant misty Higashiyama mountains
    for (x = 0; x < LW; x += 0.5) {
        var hPeak = 92 + 12 * Math.sin((x - 140) * 0.025) - 6 * Math.exp(-Math.pow((x - 168) / 40, 2)) + (noise(x / 10, 171) - 0.5) * 6;
        for (y = half(hPeak); y < 138; y += 0.5)
            put(state, x, y, FAR, 0.62 - (y - hPeak) * 0.009 + (noise(x / 4, y / 4) - 0.5) * 0.22);
        var midRidge = 112 + 8 * Math.sin((x - 60) * 0.03) + (noise(x / 7, 173) - 0.5) * 5;
        for (y = half(midRidge); y < 146; y += 0.5)
            put(state, x, y, FAR, clamp(0.14 + (y - midRidge) * 0.008, 0.06, 0.36));
    }
    // Soft cedar silhouettes along distant ridge (use FAR so HILL doesn't tint vermilion!)
    for (row = 0; row < 2; row++) {
        for (x = 120; x < LW; x += 5.5) {
            var cBase = 118 + row * 6 + hash(Math.floor(x), 177 + row) * 4;
            fir(state, x, cBase + 4, 11 + hash(Math.floor(x), 179 + row) * 10, FAR, 0.32 - row * 0.12);
        }
    }

    // Ground terrace under shrine, path, and pond
    for (x = 0; x < LW; x += 0.5) {
        var gTop = 135 - 3 * smooth((x - 140) / 36) + (noise(x / 8, 181) - 0.5) * 1.8;
        for (y = half(gTop); y < LH; y += 0.5)
            put(state, x, y, ROCK, clamp(0.28 + (noise(x / 4, y / 3) - 0.5) * 0.16, 0.12, 0.48));
    }

    // Yasaka-style 4-tier wooden Pagoda on right hillside (x = 152..196, ly = 54..134)
    var pCX = 174;
    // Golden spire finial (sorin)
    box(state, pCX - 0.7, pCX + 0.7, 54, 67, STONE, 0.96);
    for (y = 56; y < 65; y += 2.2)
        box(state, pCX - 1.5, pCX + 1.5, y, y + 0.6, STONE, 0.88);
    // 4 stacked tiers stepping wider downward
    var tiers = [
        { top: 67, roofH: 6, wallH: 7, halfRoof: 14, halfWall: 8.5 },
        { top: 80, roofH: 6.5, wallH: 7.5, halfRoof: 17.5, halfWall: 10.5 },
        { top: 94, roofH: 7, wallH: 8, halfRoof: 21, halfWall: 12.5 },
        { top: 109, roofH: 7.5, wallH: 13, halfRoof: 25, halfWall: 15 }
    ];
    for (i = 0; i < tiers.length; i++) {
        var tr = tiers[i];
        // Curved upturned kawara tile roof eaves
        for (y = tr.top; y < tr.top + tr.roofH; y += 0.5) {
            var ru = (y - tr.top) / tr.roofH;
            var rHalf = tr.halfWall * 0.6 + Math.pow(ru, 0.78) * (tr.halfRoof - tr.halfWall * 0.6);
            for (x = half(pCX - rHalf); x <= half(pCX + rHalf); x += 0.5) {
                var rLight = x < pCX ? 0.86 : 0.42;
                var ridgeLine = Math.abs(fmodPos(x - pCX, 3.0)) < 0.5 ? -0.14 : 0.04;
                put(state, x, y, ROOF, clamp(rLight - ru * 0.25 + ridgeLine, 0.12, 0.96));
            }
        }
        // Subtle upturned roof corner tips
        box(state, pCX - tr.halfRoof - 1.5, pCX - tr.halfRoof + 1, tr.top + tr.roofH - 2.2, tr.top + tr.roofH - 0.8, ROOF, 0.78);
        box(state, pCX + tr.halfRoof - 1, pCX + tr.halfRoof + 1.5, tr.top + tr.roofH - 2.2, tr.top + tr.roofH - 0.8, ROOF, 0.34);
        // Dark eaves shadow underside
        box(state, pCX - tr.halfRoof, pCX + tr.halfRoof, tr.top + tr.roofH, tr.top + tr.roofH + 0.8, ROCK, 0.12);
        // Recessed cream plaster story with dark timber columns & warm windows
        var wTop = tr.top + tr.roofH + 0.8;
        var wBot = wTop + tr.wallH;
        for (y = wTop; y < wBot; y += 0.5) {
            for (x = half(pCX - tr.halfWall); x <= half(pCX + tr.halfWall); x += 0.5) {
                var colSeam = Math.abs(x - (pCX - tr.halfWall)) < 1.2 || Math.abs(x - (pCX + tr.halfWall)) < 1.2 || Math.abs(x - pCX) < 0.8;
                if (colSeam)
                    put(state, x, y, ROCK, x < pCX ? 0.34 : 0.16);
                else
                    put(state, x, y, STONE, x < pCX ? 0.76 : 0.44);
            }
        }
        // Vermilion balcony railing band on tiers
        if (i >= 1)
            box(state, pCX - tr.halfWall - 1.8, pCX + tr.halfWall + 1.8, wBot - 2.2, wBot - 0.8, WOOD, 0.62);
        // Warm glowing shrine windows
        var wOff = tr.halfWall * 0.46;
        box(state, pCX - wOff - 1.5, pCX - wOff + 1.5, wTop + 1.8, wTop + 4.4, WINDOW, 0.08 + i * 0.05);
        box(state, pCX + wOff - 1.5, pCX + wOff + 1.5, wTop + 1.8, wTop + 4.4, WINDOW, 0.12 + i * 0.04);
    }

    // Tranquil right-foreground shrine reflection pond (LAKE)
    for (y = 148; y < 176; y += 0.5) {
        var pu = (y - 148) / 28;
        var pW = 28 + Math.sin(pu * Math.PI * 0.88) * 20;
        var pMid = 176 - pu * 4;
        var px0 = half(Math.max(126, pMid - pW));
        var px1 = half(Math.min(226, pMid + pW));
        for (x = px0; x < px1; x += 0.5) {
            if (x - px0 < 3.0 || px1 - x < 3.0 || y < 150 || y > 173.5)
                put(state, x, y, ROCK, 0.34 + speck(x, y) * 0.22);
            else
                put(state, x, y, LAKE, 0);
        }
    }
    // Pond-edge rounded stepping stones
    box(state, 132, 138, 150, 153, STONE, 0.78);
    box(state, 206, 214, 152, 155, STONE, 0.54);
    box(state, 198, 206, 166, 169, STONE, 0.62);

    // Perspective granite shrine flagstone path leading through the Torii gate
    for (y = 128; y < LH; y += 0.5) {
        var tP = (y - 128) / 53;
        var pathL = 74 - tP * 26;
        var pathR = 104 + tP * 28;
        var pRow = Math.floor(1250 / Math.max(18, y - 102));
        var seamY = fmodPos(1250 / Math.max(18, y - 102), 1) < 0.14;
        for (x = half(pathL); x <= half(pathR); x += 0.5) {
            var uP = (x - pathL) / Math.max(1, pathR - pathL);
            if (x - pathL < 2.2 || pathR - x < 2.2) {
                put(state, x, y, ROCK, 0.24);
                continue;
            }
            var stP = uP * 5 + ((pRow & 1) ? 0.5 : 0);
            var seamX = fmodPos(stP, 1) < 0.12;
            var jit = (hash(Math.floor(stP), pRow + 410) - 0.5) * 0.2;
            var toneP = 0.54 + (1 - Math.abs(uP - 0.5) * 0.9) * 0.22 + jit;
            if (seamY || seamX)
                toneP *= 0.48;
            put(state, x, y, SAND, clamp(toneP, 0.16, 0.94));
        }
    }

    // Left foreground Machiya wooden teahouse with shoji windows & chochin lanterns
    for (y = 92; y < 164; y += 0.5) {
        for (x = 0; x < 38; x += 0.5) {
            if (y < 106) {
                // Dark tiled eaves slope
                var eu = (y - 92) / 14;
                if (x <= 24 + eu * 18) {
                    var tile = Math.abs(fmodPos(x, 3.0)) < 0.5 ? -0.14 : 0.04;
                    put(state, x, y, ROOF, clamp(0.68 - eu * 0.34 + tile, 0.1, 0.92));
                }
            } else {
                // Charred cedar koshi vertical slatted wall
                var slat = Math.abs(fmodPos(x, 2.5)) < 0.6 ? -0.12 : 0.04;
                put(state, x, y, ROCK, clamp(0.32 + slat - (x > 30 ? 0.08 : 0), 0.08, 0.52));
            }
        }
    }
    box(state, 0, 42, 105.5, 107, ROCK, 0.12);
    // Warm glowing shoji paper lattice windows
    box(state, 6, 26, 118, 138, ROCK, 0.16);
    box(state, 7.5, 24.5, 119.5, 136.5, WINDOW, 0.07);
    box(state, 15.5, 16.5, 119.5, 136.5, ROCK, 0.18);
    box(state, 7.5, 24.5, 125, 126, ROCK, 0.18);
    box(state, 7.5, 24.5, 131, 132, ROCK, 0.18);
    // Two glowing hanging chochin paper lanterns spaced cleanly under machiya eaves
    box(state, 34, 35, 106.5, 111, ROCK, 0.12);
    box(state, 32, 37, 111, 117.5, WINDOW, 0.02);
    box(state, 32, 37, 111, 111.8, WOOD, 0.45);
    box(state, 32, 37, 116.7, 117.5, WOOD, 0.45);
    state.lanterns.push({ lx: 34.5, ly: 114.2, radius: 16, phase: 0.5 });

    box(state, 13, 14, 106.5, 110.5, ROCK, 0.12);
    box(state, 11, 16, 110.5, 116.5, WINDOW, 0.03);
    box(state, 11, 16, 110.5, 111.3, WOOD, 0.45);
    box(state, 11, 16, 115.7, 116.5, WOOD, 0.45);
    state.lanterns.push({ lx: 13.5, ly: 113.5, radius: 14, phase: 2.2 });

    // Hero Vermilion Torii Gate (center x=88, material WOOD tuned to vermilion red!)
    var tCX = 88;
    // Two tall slightly inward-leaning vermilion pillars
    for (y = 89; y < 154; y += 0.5) {
        var lean = ((y - 89) / 65) * 2.2;
        var lPX = tCX - 20 - lean;
        var rPX = tCX + 20 + lean;
        for (x = half(lPX - 3.0); x <= half(lPX + 3.0); x += 0.5) {
            var puL = (x - (lPX - 3.0)) / 6.0;
            put(state, x, y, y > 147 ? ROCK : WOOD, y > 147 ? 0.22 + (1 - puL) * 0.2 : 0.92 - puL * 0.58);
        }
        for (x = half(rPX - 3.0); x <= half(rPX + 3.0); x += 0.5) {
            var puR = (x - (rPX - 3.0)) / 6.0;
            put(state, x, y, y > 147 ? ROCK : WOOD, y > 147 ? 0.18 + (1 - puR) * 0.16 : 0.86 - puR * 0.62);
        }
    }
    // Lower vermilion nuki tie-beam
    box(state, tCX - 31, tCX + 31, 96, 100.5, WOOD, 0.8);
    box(state, tCX - 31, tCX + 31, 99.5, 100.8, WOOD, 0.28);
    // Upper curved kasagi lintel beam + dark kawara cap with upturned outer tips
    for (x = tCX - 38; x <= tCX + 38; x += 0.5) {
        var ku = Math.abs(x - tCX) / 38;
        var curve = ku * ku * 4.0;
        var beamTop = 86 - curve;
        for (y = half(beamTop); y < beamTop + 5.2; y += 0.5)
            put(state, x, y, WOOD, y < beamTop + 1.5 ? 0.94 : (y > beamTop + 4.0 ? 0.26 : 0.72));
        for (y = half(beamTop - 2.6); y < beamTop; y += 0.5)
            put(state, x, y, ROOF, y < beamTop - 1.5 ? 0.62 : 0.16);
    }
    // Central dark lacquered tablet plaque (gakuzuka) with gold character dot
    box(state, tCX - 3.2, tCX + 3.2, 89.5, 96.5, ROCK, 0.14);
    box(state, tCX - 2.4, tCX + 2.4, 90.2, 95.8, ROCK, 0.08);
    put(state, tCX, 91.5, STONE, 0.96);
    put(state, tCX, 93.2, STONE, 0.92);
    put(state, tCX, 94.5, STONE, 0.96);

    // Traditional carved granite Toro stone lanterns flanking the shrine path
    drawToroLantern(state, 54, 152);
    drawToroLantern(state, 122, 150);

    // Gnarled cherry trunks + overhanging pink Sakura blossom canopies
    // Upper-left branch arching gently in from edge (leaves sky HUD completely clear!)
    box(state, 0, 14, 72, 76, ROCK, 0.22);
    box(state, 10, 24, 68, 73, ROCK, 0.28);
    box(state, 20, 32, 65, 69, ROCK, 0.24);
    drawSakuraCanopy(state, [
        [10, 68, 16, 10], [26, 65, 14, 8.5], [40, 70, 11, 7], [6, 80, 11, 7]
    ], 901);

    // Right-center sakura tree beside pagoda & pond
    box(state, 136, 140, 118, 148, ROCK, 0.24);
    box(state, 131, 137, 112, 120, ROCK, 0.22);
    box(state, 139, 145, 110, 119, ROCK, 0.18);
    drawSakuraCanopy(state, [
        [136, 108, 18, 11], [122, 114, 12, 8.5], [148, 115, 11, 8]
    ], 913);

    // Far-right sakura edge crown framing the pagoda
    drawSakuraCanopy(state, [
        [214, 114, 19, 14], [202, 122, 13, 10], [224, 102, 14, 11]
    ], 925);

    // Low foreground dark sill tapering into corners for seamless bottom panel continuation
    for (x = 0; x < LW; x += 0.5) {
        var fEdge = LH - 1.8 - 7 * Math.pow(Math.max(0, 1 - x / 20), 1.6) - 7 * Math.pow(Math.max(0, 1 - (LW - x) / 20), 1.6);
        for (y = half(fEdge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
    }
}

function buildObservatory(state) {
    var x, y, i;
    state.lanterns = [];
    state.chimneys = [];
    state.fountains = [];
    state.fruits = [];

    // Distant jagged alpine mountain range with subtle valley dips
    for (x = 0; x < LW; x += 0.5) {
        var pL = 94 + Math.abs(x - 28) * 0.48;
        var pM = 108 + Math.sin((x - 95) * 0.045) * 6;
        var pR = 90 + Math.abs(x - 202) * 0.42;
        var mTop = Math.min(pL, pM, pR) + (noise(x / 6, 201) - 0.5) * 8 + (noise(x / 1.8, 202) - 0.5) * 2.5;
        var mBack = 110 + (noise(x / 9, 203) - 0.5) * 7;
        for (y = half(Math.max(mTop, 80)); y < 146; y += 0.5) {
            var spine = (x < 90 ? 28 : 202) + (y - 96) * 0.3;
            var mt = (x < spine ? 0.84 : 0.44) + (fbm(x / 7, y / 6) - 0.5) * 0.42 + (y - 110) * 0.008;
            put(state, x, y, FAR, clamp(mt, 0.14, 0.96));
            if (y > mBack)
                put(state, x, y, FAR, clamp(0.2 + (y - mBack) * 0.01, 0.1, 0.45));
        }
    }

    // Rocky alpine summit hill & meadow crest plateau (x=46..168, ly=124..132)
    for (x = 0; x < LW; x += 0.5) {
        var plateau = 128 + 18 * Math.pow(Math.max(0, Math.abs(x - 108) - 56) / 68, 1.45) + (noise(x / 6, 207) - 0.5) * 2.8;
        for (y = half(plateau); y < LH; y += 0.5) {
            var isCap = y < plateau + 5.0 + noise(x / 3, 209) * 3.0;
            if (isCap)
                put(state, x, y, GRASS, clamp(0.76 - (y - plateau) * 0.08 + speck(x, y) * 0.24, 0.22, 0.92));
            else
                put(state, x, y, ROCK, clamp(0.46 - (y - plateau) * 0.006 + (noise(x / 3.5, y / 2.2) - 0.5) * 0.32 + speck(x, y) * 0.14, 0.1, 0.72));
        }
    }

    // Alpine mirror tarn (LAKE) in right foreground reflecting stars, aurora & observatory windows
    for (y = 148; y < 175; y += 0.5) {
        var tu = (y - 148) / 27;
        var tHalf = 26 + Math.sin(tu * Math.PI * 0.9) * 22;
        var tMid = 172 - tu * 4;
        var tx0 = half(Math.max(122, tMid - tHalf));
        var tx1 = half(Math.min(222, tMid + tHalf));
        for (x = tx0; x < tx1; x += 0.5) {
            if (x - tx0 < 2.8 || tx1 - x < 2.8 || y < 150 || y > 172.5)
                put(state, x, y, ROCK, 0.34 + speck(x, y) * 0.22);
            else
                put(state, x, y, LAKE, 0);
        }
    }
    // Tarn edge mossy boulders
    box(state, 130, 138, 149, 152, ROCK, 0.58);
    box(state, 206, 215, 153, 156, ROCK, 0.42);
    box(state, 198, 204, 168, 171, ROCK, 0.48);

    // Attached Astronomer's Study Cottage (left of copper dome, x=50..96, ly=95..131)
    // Stone chimney (emits gentle wind-drifting woodsmoke!)
    for (x = 56; x < 62; x += 0.5) {
        for (y = 89; y < 107; y += 0.5)
            put(state, x, y, STONE, (x < 57.5 ? 0.92 : (x < 60.5 ? 0.62 : 0.28)) + masonry(x, y) * 0.5);
    }
    box(state, 55, 63, 88.5, 90, STONE, 0.88);
    box(state, 55, 63, 90, 90.6, ROCK, 0.16);
    state.chimneys.push({ lx: 59, ly: 88 });

    // Granite study walls
    for (y = 107; y < 132; y += 0.5) {
        for (x = 50; x < 97; x += 0.5)
            put(state, x, y, STONE, clamp(0.84 - (x - 50) * 0.008 + masonry(x, y) * 0.65, 0.22, 0.96));
    }
    // Pitched slate study roof (dark ROCK shingles so verdigris dome pops!)
    for (y = 95; y < 108; y += 0.5) {
        var rInset = (107 - y) * 0.8;
        for (x = half(48 + rInset * 0.6); x < 98; x += 0.5) {
            var sl = (y < 96 ? 0.82 : 0.46) - (y - 95) * 0.015 + (Math.abs(fmodPos(x + y * 0.5, 3)) < 0.5 ? -0.14 : 0.05);
            put(state, x, y, ROCK, clamp(sl, 0.12, 0.86));
        }
    }
    box(state, 47.5, 98, 107, 108.2, ROCK, 0.12);
    // Warm glowing arched astronomer's study bay window & porch door
    box(state, 62, 74, 113, 123, ROCK, 0.18);
    box(state, 63, 73, 114, 122, WINDOW, 0.06);
    box(state, 67.6, 68.4, 114, 122, ROCK, 0.18);
    box(state, 63, 73, 117.6, 118.4, ROCK, 0.18);
    // Porch door right beside stair landing
    box(state, 81, 89, 118, 131.5, ROCK, 0.16);
    box(state, 82, 88, 119, 131, WOOD, 0.36);
    put(state, 86.5, 125.5, STONE, 0.96);

    // Hero Hilltop Copper-Dome Observatory (center x=124, baseY=132)
    var dCX = 124, dBase = 96, dRX = 28, dRY = 26;
    // Cylindrical granite masonry drum (x=96..152, ly=96..132)
    for (y = 96; y < 132; y += 0.5) {
        for (x = dCX - dRX; x <= dCX + dRX; x += 0.5) {
            var du = (x - (dCX - dRX)) / (2 * dRX);
            var cyl = 0.96 - Math.pow(du, 1.35) * 0.72 + masonry(x, y) * 0.55;
            put(state, x, y, STONE, clamp(cyl, 0.16, 0.98));
        }
    }
    // Parapet cornice ring & base plinth
    for (x = dCX - dRX - 1.5; x <= dCX + dRX + 1.5; x += 0.5) {
        var rLight = 0.96 - ((x - (dCX - dRX)) / (2 * dRX)) * 0.65;
        put(state, x, 95.5, STONE, clamp(rLight, 0.28, 0.98));
        put(state, x, 96.5, STONE, clamp(rLight * 0.88, 0.22, 0.95));
        put(state, x, 97.5, ROCK, 0.18);
        put(state, x, 102, STONE, clamp(rLight * 0.9, 0.2, 0.92));
        put(state, x, 130.5, ROCK, 0.22);
        put(state, x, 131.5, ROCK, 0.16);
    }
    // Brass observatory observation railing band
    box(state, dCX - dRX, dCX + dRX, 94.2, 95.0, WOOD, 0.62);

    // 4 arched glowing observatory drum windows
    var obsWins = [104, 117, 131, 144];
    for (i = 0; i < obsWins.length; i++) {
        var wx = obsWins[i];
        box(state, wx - 2.6, wx + 2.6, 108, 121, ROCK, 0.18);
        box(state, wx - 1.8, wx + 1.8, 109, 120, WINDOW, 0.08 + i * 0.03);
        box(state, wx - 1.2, wx + 1.2, 107.2, 109.5, WINDOW, 0.1 + i * 0.02);
    }

    // Ribbed verdigris-copper hemispherical dome (material ROOF)
    for (y = half(dBase - dRY); y < dBase - 0.5; y += 0.5) {
        var ny = (dBase - y) / dRY;
        var rowR = Math.sqrt(Math.max(0, 1 - ny * ny)) * dRX;
        for (x = half(dCX - rowR); x <= half(dCX + rowR); x += 0.5) {
            var uR = (x - (dCX - rowR)) / Math.max(1, 2 * rowR);
            var domeLight = 0.96 - Math.pow(uR, 1.25) * 0.72 + (ny * 0.14);
            // Vertical standing-seam copper ribs
            var rib = Math.abs(fmodPos(uR * 8, 1)) < 0.09 ? -0.18 : 0.03;
            // Curved open observation slit slightly right of center
            var slitMid = dCX + 4.5 + (1 - ny) * 2.5;
            var slitW = 3.2 + (1 - ny) * 1.6;
            if (y > 71.5 && Math.abs(x - slitMid) < slitW) {
                put(state, x, y, ROCK, 0.08);
            } else if (y > 71.0 && Math.abs(x - slitMid) < slitW + 1.1) {
                put(state, x, y, WOOD, x < slitMid ? 0.86 : 0.34);
            } else {
                put(state, x, y, ROOF, clamp(domeLight + rib, 0.14, 0.98));
            }
        }
    }
    // Warm inner glow tucked inside dome slit
    state.lanterns.push({ lx: 132, ly: 83, radius: 11, phase: 0.4 });

    // Antique brass telescope barrel emerging upward-right from dome slit
    for (var ts = 0; ts <= 21; ts += 0.5) {
        var bxT = 130.5 + ts * 0.68;
        var byT = 84.0 - ts * 0.78;
        var brT = 2.1 - (ts / 21) * 0.45;
        for (var dyT = -brT; dyT <= brT; dyT += 0.5) {
            put(state, half(bxT + dyT * 0.6), half(byT + dyT * 0.6), WOOD, dyT < -0.5 ? 0.96 : (dyT > 0.7 ? 0.28 : 0.68));
        }
    }
    // Brass lens hood cap at tip of telescope
    box(state, 143.5, 146.8, 66.5, 69.2, WOOD, 0.94);

    // Winding lantern-lit stone stairway descending from study/observatory entrance toward foreground-left
    for (y = 132; y < LH; y += 0.5) {
        var su = (y - 132) / 49;
        var sCenter = 92 - su * 44 - Math.sin(su * Math.PI * 0.8) * 14;
        var sHalf = 8 + su * 10;
        var stepBand = Math.floor(y / 3.2);
        var isRiser = fmodPos(y, 3.2) < 0.8;
        for (x = half(sCenter - sHalf); x <= half(sCenter + sHalf); x += 0.5) {
            if (x - (sCenter - sHalf) < 2.2 || (sCenter + sHalf) - x < 2.2) {
                put(state, x, y, ROCK, 0.3 + speck(x, y) * 0.12);
                continue;
            }
            var stTone = (isRiser ? 0.34 : 0.76) - Math.abs(x - sCenter) / sHalf * 0.18 + speck(x, y) * 0.1;
            if ((stepBand & 1) === 1 && !isRiser)
                stTone -= 0.06;
            put(state, x, y, SAND, clamp(stTone, 0.16, 0.94));
        }
    }

    // 4 antique brass footpath lamp posts winding up the stairway
    var lamps = [
        { lx: 34, baseY: 168, h: 11, r: 15, phase: 0.7 },
        { lx: 56, baseY: 155, h: 10, r: 13, phase: 1.9 },
        { lx: 78, baseY: 144, h: 9.5, r: 12, phase: 3.1 },
        { lx: 99, baseY: 133, h: 8.5, r: 12, phase: 4.5 }
    ];
    for (i = 0; i < lamps.length; i++) {
        var lp = lamps[i];
        box(state, lp.lx - 0.6, lp.lx + 0.6, lp.baseY - lp.h, lp.baseY, WOOD, 0.42);
        box(state, lp.lx - 1.5, lp.lx + 1.5, lp.baseY - lp.h - 2.6, lp.baseY - lp.h, WINDOW, 0.03);
        box(state, lp.lx - 1.8, lp.lx + 1.8, lp.baseY - lp.h - 3.3, lp.baseY - lp.h - 2.6, WOOD, 0.68);
        state.lanterns.push({ lx: lp.lx, ly: lp.baseY - lp.h - 1.3, radius: lp.r, phase: lp.phase });
    }

    // Crisp alpine fir trees along left & right mountain slopes
    var pines = [
        [12, 158, 34, 0.66], [24, 150, 28, 0.56], [37, 142, 22, 0.48],
        [182, 144, 30, 0.46], [198, 146, 36, 0.38], [214, 150, 42, 0.32]
    ];
    for (i = 0; i < pines.length; i++)
        fir(state, pines[i][0], pines[i][1], pines[i][2], GRASS, pines[i][3]);

    // Low foreground dark ridge sill tapering cleanly into bottom corners
    for (x = 0; x < LW; x += 0.5) {
        var fEdge = LH - 2.0 - 9 * Math.pow(Math.max(0, 1 - x / 24), 1.6) - 9 * Math.pow(Math.max(0, 1 - (LW - x) / 24), 1.6);
        for (y = half(fEdge); y < LH; y += 0.5)
            put(state, x, y, FRONT, 0);
    }
}

function setScene(state, kind) {
    var normKind = normalizeScene(kind);
    if (state.sceneKind === normKind)
        return;

    var cached = _sceneCache[normKind];
    if (cached) {
        state.sceneKind = normKind;
        state.isCastle = cached.isCastle;
        state.waterMode = cached.waterMode;
        state.horizonPx = cached.horizonPx;
        state.shoreY = cached.shoreY;
        state.mistCenterY = cached.mistCenterY;
        state.dawnMistY = cached.dawnMistY;
        state.sunArcHigh = cached.sunArcHigh;
        state.lanterns = cached.lanterns;
        state.chimneys = cached.chimneys;
        state.fountains = cached.fountains;
        state.fruits = cached.fruits;
        state.colors = cached.colors;
        state.paints = cached.paints;
        state.mat = cached.mat;
        state.tone = cached.tone;
        state.surf = cached.surf;
        state.beachY = cached.beachY;
        state.skyline = cached.skyline;
        state.lakeBounds = cached.lakeBounds;
        state.art = cached.art;
        state.stillKey = "";
        state.lastCloudCover = -1;
        state.lastCloudDrift = -1;
        state._prevBuf = null;
        return;
    }

    state.sceneKind = normKind;
    state.isCastle = normKind === "castle";
    if (normKind === "coast") {
        state.waterMode = "sea";
        state.horizonPx = SEA_PX;
        state.shoreY = SEA;
        state.mistCenterY = 134;
        state.dawnMistY = 126;
        state.sunArcHigh = false;
    } else if (normKind === "castle") {
        state.waterMode = "lake";
        state.horizonPx = Math.floor(143 * SY);
        state.shoreY = SHORE;
        state.mistCenterY = 146;
        state.dawnMistY = 151;
        state.sunArcHigh = true;
    } else if (normKind === "forest") {
        state.waterMode = "lake";
        state.horizonPx = Math.floor(138 * SY);
        state.shoreY = 144;
        state.mistCenterY = 140;
        state.dawnMistY = 142;
        state.sunArcHigh = true;
    } else if (normKind === "damascus") {
        state.waterMode = "none";
        state.horizonPx = Math.floor(126 * SY);
        state.shoreY = 145;
        state.mistCenterY = 138;
        state.dawnMistY = 136;
        state.sunArcHigh = true;
    } else if (normKind === "house") {
        state.waterMode = "lake";
        state.horizonPx = Math.floor(146 * SY);
        state.shoreY = 148;
        state.mistCenterY = 140;
        state.dawnMistY = 142;
        state.sunArcHigh = true;
    } else if (normKind === "kyoto") {
        state.waterMode = "lake";
        state.horizonPx = Math.floor(146 * SY);
        state.shoreY = 148;
        state.mistCenterY = 138;
        state.dawnMistY = 138;
        state.sunArcHigh = true;
    } else {
        state.waterMode = "lake";
        state.horizonPx = Math.floor(146 * SY);
        state.shoreY = 148;
        state.mistCenterY = 138;
        state.dawnMistY = 140;
        state.sunArcHigh = true;
    }
    state.lanterns = [];
    state.chimneys = [];
    state.fountains = [];
    state.fruits = [];
    state.colors = cloneColors(COLORS_BASE);
    state.paints = clonePaints(PAINTS_BASE);
    state.mat = new Uint8Array(PIXELS);
    state.mat.fill(AIR);
    state.tone = new Float32Array(PIXELS);
    state.surf = new Uint8Array(PIXELS);
    state.beachY = new Float32Array(PW);
    state.skyline = new Int32Array(PW);
    state.lakeBounds = new Int32Array(PH * 2);
    state.stillKey = "";
    state.lastCloudCover = -1;
    state.lastCloudDrift = -1;
    state._prevBuf = null;
    state.art = [];
    for (var i = 0; i < SCENES; i++)
        state.art.push(null);

    if (normKind === "coast") {
        for (var s = 0; s < SCENES; s++) {
            var p = state.paints[s];
            for (var k = 0; k < 3; k++) {
                var st = p.stone[k];
                p.stone[k] = blend(greyColor(st, 0.5), 0xffffff, (s === NIGHT || s === STORM) ? 0.06 : 0.12 * k);
                p.roof[k] = timesColor(blend(st, 0xffffff, 0.15), k ? 0xd8604c : 0xb06058);
                p.rock[k] = blend(greyColor(p.rock[k], 0.55), p.lake[0], 0.22);
                p.wood[k] = greyColor(p.wood[k], 0.15);
                p.grass[k] = greyColor(p.grass[k], 0.15);
                p.far[k] = greyColor(p.far[k], 0.2);
            }
            for (var l = 0; l < 2; l++) {
                p.lake[l] = greyColor(p.lake[l], 0.22);
                state.colors[s].cloud[l] = greyColor(state.colors[s].cloud[l], 0.15);
            }
            for (var sk = 0; sk < 8; sk++)
                state.colors[s].sky[sk] = greyColor(state.colors[s].sky[sk], 0.2);
            state.colors[s].ink[0] = greyColor(state.colors[s].ink[0], 0.2);
        }
        buildCoast(state);
    } else if (normKind === "castle") {
        buildCastle(state);
    } else if (normKind === "forest") {
        for (var fs = 0; fs < SCENES; fs++) {
            var fp = state.paints[fs];
            for (var fk = 0; fk < 3; fk++) {
                // Slightly richer mossy pine greens & warmer timber log tones
                fp.grass[fk] = blend(fp.grass[fk], fs === NIGHT ? 0x0e2a26 : (fs === SNOW ? 0xdfebf4 : 0x2c603c), fs === SNOW ? 0.15 : 0.32);
                fp.wood[fk] = blend(fp.wood[fk], fs === NIGHT ? 0x162426 : 0x5c3c28, 0.38);
                fp.stone[fk] = blend(fp.stone[fk], fs === NIGHT ? 0x2a2420 : 0x8f623c, 0.34);
                fp.roof[fk] = blend(fp.roof[fk], fs === NIGHT ? 0x141d29 : 0x4c2b22, 0.28);
                fp.far[fk] = blend(fp.far[fk], fp.grass[fk], 0.18);
            }
        }
        buildForest(state);
    } else if (normKind === "damascus") {
        for (var ds = 0; ds < SCENES; ds++) {
            var dp = state.paints[ds];
            var isCold = ds === NIGHT || ds === STORM || ds === SNOW;
            for (var dk = 0; dk < 3; dk++) {
                // Authentic Old Damascus warm cream limestone vs dark basalt ablaq striping
                dp.stone[dk] = blend(dp.stone[dk], isCold ? 0x4d4a58 : 0xe9cfa0, isCold ? 0.12 : 0.36);
                dp.rock[dk] = blend(greyColor(dp.rock[dk], 0.65), isCold ? 0x0e1424 : 0x3b3532, 0.42);
                dp.roof[dk] = blend(dp.roof[dk], isCold ? 0x251a1c : 0x6f3e24, 0.44);
                dp.wood[dk] = blend(dp.wood[dk], isCold ? 0x22191c : 0x5c3824, 0.72);
                dp.grass[dk] = blend(dp.grass[dk], isCold ? 0x183024 : 0x487c3a, 0.34);
                dp.far[dk] = blend(dp.far[dk], isCold ? 0x26324d : 0xd4b690, isCold ? 0.14 : 0.24);
            }
        }
        buildDamascus(state);
    } else if (normKind === "house") {
        for (var hs = 0; hs < SCENES; hs++) {
            var hp = state.paints[hs];
            var hCold = hs === NIGHT || hs === STORM || hs === SNOW;
            for (var hk = 0; hk < 3; hk++) {
                hp.stone[hk] = blend(hp.stone[hk], hCold ? 0x524e5e : 0xedd6ae, hCold ? 0.14 : 0.36);
                hp.rock[hk] = blend(greyColor(hp.rock[hk], 0.68), hCold ? 0x0d1322 : 0x373230, 0.44);
                hp.roof[hk] = blend(hp.roof[hk], hCold ? 0x381e22 : 0x8a3a2c, 0.46);
                hp.wood[hk] = blend(hp.wood[hk], hCold ? 0x22181a : 0x5a3622, 0.74);
                hp.grass[hk] = blend(hp.grass[hk], hCold ? 0x163022 : 0x3f7836, 0.38);
                hp.far[hk] = blend(hp.far[hk], hCold ? 0x26324d : 0xd8bc98, hCold ? 0.14 : 0.24);
            }
        }
        buildDamascusHouse(state);
    } else if (normKind === "kyoto") {
        for (var ks = 0; ks < SCENES; ks++) {
            var kp = state.paints[ks];
            var kNight = ks === NIGHT;
            var kStorm = ks === STORM || ks === RAIN;
            var kSnow = ks === SNOW;
            var kWarm = ks === DAWN || ks === GOLDEN || ks === DUSK;
            var vermBase = kNight ? 0x521822 : (kStorm ? 0x6f2828 : (kSnow ? 0xc23c36 : (kWarm ? 0xbe3424 : 0xd83b2c)));
            var sakuraBase = kNight ? 0x7a4e74 : (kStorm ? 0xa8768c : (kSnow ? 0xf8e2ea : (kWarm ? 0xf4a0a2 : 0xf7aac2)));
            var sakuraLight = kNight ? 0xa67aa0 : (kStorm ? 0xc9a0b0 : (kSnow ? 0xffffff : 0xffdce8));
            var sakuraDark = kNight ? 0x3e2640 : (kStorm ? 0x6d485c : (kSnow ? 0xd4b6c4 : 0xc66482));
            kp.wood = [blend(vermBase, 0x18080a, 0.52), vermBase, blend(vermBase, 0xffa07a, 0.38)];
            kp.grass = [sakuraDark, sakuraBase, sakuraLight];
            for (var kk = 0; kk < 3; kk++) {
                kp.roof[kk] = blend(kp.roof[kk], kNight ? 0x111828 : (kSnow ? 0xd8e4ef : 0x263242), kSnow ? 0.52 : 0.62);
                kp.rock[kk] = blend(greyColor(kp.rock[kk], 0.72), kNight ? 0x101420 : 0x2d2826, 0.54);
                kp.stone[kk] = blend(kp.stone[kk], kNight ? 0x454a5c : 0xdfd3be, kNight ? 0.25 : 0.32);
                kp.far[kk] = blend(kp.far[kk], kNight ? 0x16283c : 0x2e5858, 0.26);
            }
        }
        buildKyoto(state);
    } else {
        for (var os = 0; os < SCENES; os++) {
            var op = state.paints[os];
            var oNight = os === NIGHT;
            var oSnow = os === SNOW;
            var oWarm = os === DAWN || os === GOLDEN || os === DUSK;
            var copper = oNight ? 0x24565e : (oSnow ? 0xb8d4d8 : (oWarm ? 0x4c7c72 : 0x3e8c82));
            var brass = oNight ? 0x70582c : (oWarm ? 0xc8903c : 0xd4a448);
            op.roof = [blend(copper, 0x0c1820, 0.48), copper, blend(copper, oSnow ? 0xffffff : 0x9ce0cf, 0.42)];
            op.wood = [blend(brass, 0x1c140a, 0.48), brass, blend(brass, 0xfff0b8, 0.44)];
            for (var ok = 0; ok < 3; ok++) {
                op.stone[ok] = blend(op.stone[ok], oNight ? 0x46526b : 0xd4d6dc, 0.32);
                op.rock[ok] = blend(greyColor(op.rock[ok], 0.7), oNight ? 0x101624 : 0x2b313a, 0.44);
                op.grass[ok] = blend(op.grass[ok], oNight ? 0x122a2a : (oSnow ? 0xdfebf4 : 0x2f5e42), oSnow ? 0.28 : 0.36);
            }
        }
        buildObservatory(state);
    }

    // Precompute beach profile, skyline height map, and lake row bounds.
    for (var bx = 0; bx < PW; bx++) {
        state.beachY[bx] = beach(bx / SX);
        var sy = 0;
        while (sy < PH - 1 && state.mat[sy * PW + bx] === AIR)
            sy++;
        state.skyline[bx] = sy;
    }
    for (var ly = 0; ly < PH; ly++) {
        var minX = PW;
        var maxX = 0;
        var rowOff = ly * PW;
        for (var lx = 0; lx < PW; lx++) {
            if (state.mat[rowOff + lx] === LAKE) {
                if (lx < minX) minX = lx;
                if (lx + 1 > maxX) maxX = lx + 1;
            }
        }
        state.lakeBounds[ly * 2] = minX;
        state.lakeBounds[ly * 2 + 1] = maxX;
    }

    _sceneCache[normKind] = {
        isCastle: state.isCastle,
        waterMode: state.waterMode,
        horizonPx: state.horizonPx,
        shoreY: state.shoreY,
        mistCenterY: state.mistCenterY,
        dawnMistY: state.dawnMistY,
        sunArcHigh: state.sunArcHigh,
        lanterns: state.lanterns,
        chimneys: state.chimneys,
        fountains: state.fountains,
        fruits: state.fruits,
        colors: state.colors,
        paints: state.paints,
        mat: state.mat,
        tone: state.tone,
        surf: state.surf,
        beachY: state.beachY,
        skyline: state.skyline,
        lakeBounds: state.lakeBounds,
        art: state.art
    };
}

// Lazy per-lighting painter (caches art[s] on first view).
function ensurePainted(state, s) {
    if (state.art[s] !== null)
        return state.art[s];

    var art = new Uint32Array(PIXELS);
    var p = state.paints[s];
    var sand = [
        blend(p.stone[0], p.rock[0], 0.45),
        blend(p.stone[1], p.rock[1], 0.45),
        blend(p.stone[2], p.rock[2], 0.45)
    ];
    var pairs = [null, p.stone, p.roof, p.rock, p.grass, null, p.far, p.wood, p.wood, null, null, sand];
    var above = new Int32Array(PW);
    var mat = state.mat;
    var tone = state.tone;
    var isSea = state.waterMode === "sea";
    var shoreY = state.shoreY;
    var shorePx = Math.floor(shoreY * SY);
    var dawnMistY = state.dawnMistY;
    var sky7 = state.colors[s].sky[7];
    var ink0 = state.colors[s].ink[0];

    for (var j = 0; j < PH; j++) {
        var ly = j / SY;
        for (var i = 0; i < PW; i++) {
            var idx = j * PW + i;
            var m = mat[idx];
            var lx = i / SX;
            var t = tone[idx];
            var grain = bayer(i, j);
            var c = 0;

            if (m === AIR) {
                c = sky7;
            } else if (m === FRONT) {
                c = ink0;
            } else if (m === WINDOW) {
                c = t < p.lit
                    ? blend(0xffb43c, 0xffe79a, hash(i, j) * 0.5 + (t * 7 - Math.floor(t * 7)) * 0.5)
                    : (t >= 1 ? blend(p.wood[0], p.lake[0], 0.5) : blend(p.stone[0], 0x05080f, 0.35));
            } else if (m === LAKE) {
                if (isSea) {
                    var d = ly - SEA;
                    var n = noise(lx / (4 + d * 0.7), ly / (0.7 + d * 0.03)) * 0.6 + noise(lx / 3, ly / 0.6 + 9) * 0.4;
                    c = blend(p.lake[0], p.lake[1], Math.floor(clamp(0.78 - d / 58 + (n - 0.5) * 0.8, 0, 0.99) * 6 + grain * 0.8) / 6);
                    var srcRow = Math.floor(above[i] - (j - above[i]) * 1.3);
                    if (srcRow > 0 && srcRow < PH && mat[srcRow * PW + i] !== AIR && mat[srcRow * PW + i] !== LAKE && n < 0.62)
                        c = blend(c, art[srcRow * PW + i], 0.42 * (1 - Math.min((j - above[i]) / (46 * SY), 1)));
                    art[idx] = c;
                    continue;
                }
                var from = Math.max(
                    Math.floor(shorePx * 2 - 1 - j - (ly - shoreY) * 3.2 * SY),
                    Math.floor(60 * SY)
                );
                if (from >= j)
                    from = Math.max(0, j - 1);
                var ln = noise(lx / 14, ly / 1.1) * 0.62 + noise(lx / 4.5, ly / 0.8 + 9) * 0.38;
                var base = (ln > 0.6 ? 0.75 : (ln > 0.54 ? 0.55 : (ln > 0.46 ? 0.34 : 0.08))) + 0.12 * (1 - (ly - 143) / 38);
                c = blend(p.lake[0], p.lake[1], Math.floor(clamp(base, 0, 0.99) * 6 + grain * 0.8) / 6);
                if (ly >= shoreY && from >= 0 && from < j && mat[from * PW + i] !== AIR && ln < 0.6)
                    c = blend(c, art[from * PW + i], 0.32);
            } else {
                var openAbove = j > 0 && mat[(j - 1) * PW + i] !== m && mat[(j - 1) * PW + i] !== WINDOW;
                if (s === SNOW && m === STONE && openAbove)
                    t = 1.2;
                if (s === SNOW && m === ROOF)
                    t = t * 0.8 + 0.45;
                if (s === SNOW && m === ROCK)
                    t = t > 0.42 ? t + 0.35 : t * 0.8;
                t = clamp(Math.floor(t * 10 + grain * 0.7) / 10, 0, 1);
                if (s === SNOW && m === SAND)
                    t = t * 0.5 + 0.5;
                var pal = pairs[m];
                c = t < 0.5 ? blend(pal[0], pal[1], t * 2) : blend(pal[1], pal[2], t * 2 - 1);
            }

            if (m !== LAKE)
                above[i] = j;

            if (s === DAWN && m !== FRONT && m !== AIR) {
                var low = Math.exp(-Math.pow((ly - dawnMistY) / 7, 2)) * (0.55 + fbm(lx / 24, ly / 4) * 0.8);
                if (low > 0.08)
                    c = blend(c, sky7, Math.min(0.8, Math.floor(low * 8 + grain * 0.8) / 10));
            }
            art[idx] = c;
        }
    }

    state.art[s] = art;
    return art;
}

// ---------- atmosphere & animated layers ----------
function puffClouds(state, cover, drift) {
    if (cover === state.lastCloudCover && Math.abs(drift - state.lastCloudDrift) < 0.05)
        return;
    state.lastCloudCover = cover;
    state.lastCloudDrift = drift;
    var cloud = state.cloud;
    cloud.fill(0);
    if (cover < 0.15)
        return;

    for (var i = 0; i < 9; i++) {
        var here = smooth((cover * 9 - i) * 0.8);
        if (here <= 0)
            continue;
        var wide = (17 + hash(i, 1) * 15) * here;
        var span = LW + 90;
        var cx = fmodPos(hash(i * 7, 2) * 40 + i * 137 + drift * (6 + 5 * hash(i, 3)), span) - 45;
        var base = 62 + ((i * 5) % 9) * 4.6;
        for (var j = 0; j < 26; j++) {
            var big = j < 9;
            var at = big ? (j / 4.0 - 1) : (hash(i, j + 40) * 2 - 1);
            var hill = 1 - at * at;
            var r = big
                ? Math.max(1.5, wide * (0.13 + 0.2 * hill) * (0.75 + hash(i, j + 10) * 0.5))
                : wide * (0.05 + 0.07 * hash(i, j + 70));
            var px = cx + at * wide;
            var py = big
                ? base - r * (0.35 + 0.3 * (1 - Math.abs(at)))
                : base - wide * (0.12 + 0.38 * hill) * (0.6 + 0.5 * hash(i, j + 90));
            var y0 = Math.max(0, Math.floor((py - r) * SY));
            var y1 = Math.min(SKY_PX - 1, Math.floor(base * SY));
            var x0 = Math.max(0, Math.floor((px - r) * SX));
            var x1 = Math.min(PW - 1, Math.floor((px + r) * SX));
            for (var y = y0; y <= y1; y++) {
                var uy = y / SY;
                var dy = uy - py;
                var rowOff = y * PW;
                for (var x = x0; x <= x1; x++) {
                    var ux = x / SX;
                    var dx = ux - px;
                    if (dx * dx + dy * dy < r * r) {
                        var lit = 0.62 - (dy + dx * 0.35) / r * 0.5 - (uy - base + wide * 0.4) / wide * 0.5 + (noise((ux - cx) / 2.2, uy / 1.5) - 0.5) * 0.3;
                        var prev = cloud[rowOff + x] * 0.8;
                        var next = clamp(lit, 0.02, 1);
                        cloud[rowOff + x] = prev > next ? prev : next;
                    }
                }
            }
        }
        // Thin flat cloud streaks underneath
        for (var k = 0; k < 2; k++) {
            var sy = Math.floor(base * SY) - k;
            if (sy < 0 || sy >= SKY_PX)
                continue;
            var sx0 = Math.max(0, Math.floor((cx - wide * 1.4) * SX));
            var sx1 = Math.min(PW - 1, Math.floor((cx + wide * 1.4) * SX));
            var sOff = sy * PW;
            for (var sx = sx0; sx <= sx1; sx++) {
                if (Math.abs(sx / SX - cx + ((k & 1) - 0.5) * 5) < wide * (1.4 - k * 0.16)) {
                    if (cloud[sOff + sx] < 0.35)
                        cloud[sOff + sx] = 0.35;
                }
            }
        }
    }
}

function buildLid(state, drift) {
    var lid = state.lid;
    for (var y = 0; y < LID_H; y++) {
        var ly = (y * LID) / SY;
        for (var x = 0; x < LID_W; x++) {
            var lx = (x * LID) / SX;
            lid[y * LID_W + x] = fbm(lx / 46.0 + drift * 0.05, ly / 13.0) * 1.15 - 0.3 + 0.45 * (ly / SKY);
        }
    }
}

function sampleGrid(grid, x, y) {
    var i = Math.floor(x / LID);
    var j = Math.floor(y / LID);
    var fx = (x - i * LID) / LID;
    var fy = (y - j * LID) / LID;
    var a = grid[j * LID_W + i];
    var b = grid[j * LID_W + i + 1];
    var c = grid[(j + 1) * LID_W + i];
    var d = grid[(j + 1) * LID_W + i + 1];
    return mix(mix(a, b, fx), mix(c, d, fx), fy);
}

function buildMist(state, clock) {
    var mist = state.mist;
    var center = state.mistCenterY;
    for (var y = 0; y < LID_H; y++) {
        var uy = (y * LID) / SY;
        var low = Math.exp(-Math.pow((uy - center) / 34, 2));
        var high = 0.3 + 0.2 * smooth((uy - 40) / 60);
        for (var x = 0; x < LID_W; x++) {
            var lx = (x * LID) / SX;
            var bank = fbm(lx / 55.0 + clock * 0.045, uy / 15 + 3) * 0.65 + noise(lx / 23.0 - clock * 0.03, uy / 7 + 40) * 0.35;
            mist[y * LID_W + x] = clamp((bank - 0.3) * 2.1, 0, 1) * (low > high ? low : high) + low * 0.22;
        }
    }
}

function fogged(state, p, x, y, grain, fog) {
    if (fog <= 0)
        return p;
    var a = Math.floor(Math.min(sampleGrid(state.mist, x, y), 1) * fog * 10 + grain) / 10 * 0.9;
    return a > 0 ? blend(p, 0xd3d9d4, Math.min(a, 0.88)) : p;
}

function skyPixel(state, s, x, y, grain, rowColor, env) {
    var c = state.colors[s];
    var ux = x / SX;
    var uy = y / SY;
    var p = rowColor;
    if (s >= STORM) {
        var u = 14 * clamp(sampleGrid(state.lid, x, y), 0, 0.999);
        var n = Math.min(14, Math.floor(u + grain));
        p = (n & 1) ? blend(c.sky[n >> 1], c.sky[Math.min(7, (n >> 1) + 1)], 0.5) : c.sky[n >> 1];
        if (s === FOG && Math.hypot(ux - env.sx, uy - env.sy) < 13 && env.mood.night < 0.5)
            p = blend(p, 0xfff6e0, 0.55);
        return p;
    }
    var covered = env.mood.cover > 0.9;
    if (s === NIGHT && !covered) {
        var mdx = ux - env.mx;
        var mdy = uy - env.my;
        var md = (Math.abs(mdx) < 40 && Math.abs(mdy) < 40) ? Math.hypot(mdx, mdy) : 99;
        if (md < 11) {
            var sea = fbm(mdx / 6 + 20, mdy / 6 + 7);
            var v = 1 - smooth((sea - 0.5) * 9) * 0.3 - Math.max(0, (mdx + mdy) / 11 - 0.55) * 0.5;
            if (Math.abs(Math.hypot(mdx + 3, mdy - 5) - 1.6) < 0.4 || Math.abs(Math.hypot(mdx - 5, mdy - 2) - 1.3) < 0.4)
                v -= 0.12;
            p = blend(0x8d96a0, c.ink[3], Math.floor(clamp(v, 0, 1) * 6 + grain) / 7);
        } else if (md < 45 && 0.75 * Math.exp(-(md - 11) / 8) > grain) {
            p = blend(p, 0x7f9fc0, 0.28);
        } else if (y < Math.floor(PH * 0.62) && (y >= SKY_PX || state.cloud[y * PW + x] <= 0)) {
            state.bare[y * PW + x] = 1;
        }
    } else if (s !== NIGHT && !covered) {
        var sdx = ux - env.sx;
        var sdy = uy - env.sy;
        var sd = (Math.abs(sdx) < 60 && Math.abs(sdy) < 60) ? Math.hypot(sdx, sdy) : 99;
        if (sd < 14) {
            p = c.ink[3];
        } else if (sd < 60) {
            var glow = Math.floor(Math.exp(-(sd - 14) / 14) * 4 + grain) / 4;
            if (glow > 0)
                p = blend(p, c.ink[3], Math.min(glow, 1) * 0.5);
        }
    }
    if (y < SKY_PX) {
        var cl = state.cloud[y * PW + x];
        if (cl > 0) {
            var step = clamp(Math.floor(cl * 4 + grain * 0.9), 0, 4);
            p = blend(c.cloud[0], c.cloud[1], step / 4.0);
        }
    }
    return p;
}

function renderStill(state, env, clock) {
    var m = env.mood;
    puffClouds(state, Math.min(m.cover, 0.75), clock * 0.06 + env.hour * 2.2);
    if (env.s0 >= STORM || env.s1 >= STORM)
        buildLid(state, clock * (0.5 + m.storm * 0.9) + env.hour * 2.2);
    if (m.fog > 0)
        buildMist(state, clock + env.hour * 9);

    var art0 = ensurePainted(state, env.s0);
    var art1 = env.s1 === env.s0 ? art0 : ensurePainted(state, env.s1);
    var arts = [art0, art1];
    var scenes = [env.s0, env.s1];
    var dims = [env.dim0, env.dim1];
    var mat = state.mat;
    var tone = state.tone;
    var still = state.stillBuf;
    state.bare.fill(0);

    var rows0 = state.rows0;
    var rows1 = state.rows1;
    var sky0 = state.colors[scenes[0]].sky;
    var sky1 = state.colors[scenes[1]].sky;

    for (var y = 0; y < PH; y++) {
        var py = y / SY;
        for (var g = 0; g < 4; g++) {
            var gr = bayer(g, y);
            var n0 = Math.min(14, Math.floor(py / 8.0 + gr));
            var n1 = n0;
            rows0[g] = (n0 & 1) ? blend(sky0[n0 >> 1], sky0[Math.min(7, (n0 >> 1) + 1)], 0.5) : sky0[n0 >> 1];
            rows1[g] = (n1 & 1) ? blend(sky1[n1 >> 1], sky1[Math.min(7, (n1 >> 1) + 1)], 0.5) : sky1[n1 >> 1];
        }
        var rowOff = y * PW;
        var pickRow = state.pick[y & 3];
        for (var x = 0; x < PW; x++) {
            var idx = rowOff + x;
            var mv = mat[idx];
            var i = pickRow[x & 3];
            var s = scenes[i];
            var grain = bayer(x, y);
            var p;
            if (mv === FRONT) {
                p = dims[i] ? dimColor(state.colors[s].ink[0]) : state.colors[s].ink[0];
            } else if (mv === LAKE) {
                p = 0;
            } else {
                var lit = dims[i] && mv === WINDOW && tone[idx] < 0.6;
                if (lit)
                    p = 0xffcf6a;
                else if (mv === AIR)
                    p = skyPixel(state, s, x, y, grain, i ? rows1[x & 3] : rows0[x & 3], env);
                else
                    p = arts[i][idx];
                p = fogged(state, p, x, y, grain, m.fog);
                if (dims[i] && !lit)
                    p = dimColor(p);
                else if (lit && m.fog > 0.5)
                    p = blend(p, 0x59646f, 0.25);
            }
            still[idx] = p;
        }
    }
}

function noiseRow(out, from, to, x0, step, y) {
    var iy = Math.floor(y);
    var fy = smooth(y - iy);
    for (var i = from; i < to;) {
        var u = x0 + i * step;
        var ix = Math.floor(u);
        var end = Math.min(to, i + Math.ceil((ix + 1 - u) / step));
        var a = mix(hash(ix, iy), hash(ix, iy + 1), fy);
        var b = mix(hash(ix + 1, iy), hash(ix + 1, iy + 1), fy) - a;
        var f = u - ix;
        if (end <= i)
            end = i + 1;
        for (var k = 0; k < end - i; k++) {
            var v = f + k * step;
            out[i + k] = a + b * (v * v * (3 - 2 * v));
        }
        i = end;
    }
}

function renderSea(state, env, clock) {
    var out = state.frameBuf;
    var m = env.mood;
    var push = state.rowPush;
    var swell = state.rowSwell;
    var glit = state.rowGlit;
    var fine = state.rowFine;
    var wash = state.rowWash;
    var ebb = state.rowEbb;
    var lines = state.breakerLines;
    var thick = state.breakerThick;
    var first = state.breakerFirst;
    var last = state.breakerLast;
    var sand = state.beachY;
    var mat = state.mat;
    var surf = state.surf;

    var art0 = ensurePainted(state, env.s0);
    var art1 = env.s1 === env.s0 ? art0 : ensurePainted(state, env.s1);
    var arts = [art0, art1];
    var scenes = [env.s0, env.s1];
    var dims = [env.dim0, env.dim1];

    var shiny = m.cover < 0.9 && (env.s0 < STORM || env.s1 < STORM);
    var wild = m.storm + m.rain * 0.35;
    var up = 0.5 + 0.5 * Math.sin(clock * 0.55);

    noiseRow(push, 0, PW, clock * 0.1, 1 / (30.0 * SX), clock * 0.12);
    for (var x = 0; x < PW; x++) {
        wash[x] = sand[x] + (push[x] - 0.35) * 5 + up * 3.2 + wild * 1.5;
        ebb[x] = 0.1 * Math.sin(clock * 0.9 + (x / SX) * 0.04);
    }

    for (var b = 0; b < 4; b++) {
        var at = clock * 0.055 + b / 4.0;
        var bp = at - Math.floor(at);
        noiseRow(push, 0, PW, b * 31 + Math.floor(at) * 17, 1 / (70.0 * SX), 5);
        thick[b] = (0.4 + bp * 1.7) * smooth(bp * 5) * (1 + wild * 0.5);
        var minL = 999;
        var maxL = 0;
        var bl = lines[b];
        for (var bx = 0; bx < PW; bx++) {
            var val = 140 + (sand[bx] - 140) * (bp * 0.75 + bp * bp * 0.25) + (push[bx] - 0.5) * (2 + 3.5 * bp);
            bl[bx] = val;
            if (val < minL) minL = val;
            if (val > maxL) maxL = val;
        }
        first[b] = minL - thick[b] * 3.2;
        last[b] = maxL + 1.1;
    }

    var foams = [0, 0];
    var films = [0, 0];
    for (var si = 0; si < 2; si++) {
        var isN = scenes[si] === NIGHT;
        foams[si] = blend(state.paints[scenes[si]].lake[1], isN ? 0x9db4d0 : 0xffffff, isN ? 0.55 : 0.72);
        films[si] = isN ? 0x9db4d0 : 0xffffff;
    }

    var reachX0 = env.s0 === NIGHT ? env.mx : env.sx;
    var reachX1 = env.s1 === NIGHT ? env.mx : env.sx;
    var minReach = Math.min(reachX0, reachX1);
    var maxReach = Math.max(reachX0, reachX1);

    for (var y = SEA_PX; y < PH; y++) {
        var uy = y / SY;
        var d = uy - SEA;
        var far = 90 / (d + 7);
        var reach = 5 + d * 0.75;
        var g0 = 0;
        var g1 = PW;
        if (shiny) {
            g0 = clamp(Math.floor((minReach - reach * 2.4) * SX - 2), 0, PW);
            g1 = clamp(Math.floor((maxReach + reach * 2.4) * SX + 3), g0, PW);
        }
        var near = state.nearBuf;
        var nearCount = 0;
        for (var bk = 0; bk < 4; bk++) {
            if (uy >= first[bk] && uy <= last[bk])
                near[nearCount++] = bk;
        }

        noiseRow(swell, 0, PW, clock * 0.12, 1 / ((9 + d * 2.2) * SX), far * 3.2 + clock * (0.55 + wild * 0.5));
        noiseRow(push, 0, PW, -clock * 0.2, 1 / ((7 + d * 0.5) * SX), uy / 1.2 - clock * 0.6);
        if (shiny && g0 < g1) {
            noiseRow(glit, g0, g1, -clock * 0.25, 1 / (14.0 * SX), uy / 0.8 + clock * 0.5);
            noiseRow(fine, g0, g1, 0, 0.2 / SX, uy / 0.6 - clock * 0.6);
        }

        var rowOff = y * PW;
        var pickRow = state.pick[y & 3];
        for (var rx = 0; rx < PW; rx++) {
            var idx = rowOff + rx;
            var what = mat[idx];
            if (what !== LAKE && what !== SAND)
                continue;
            var i = pickRow[rx & 3];
            var s = scenes[i];
            var paint = state.paints[s];
            var grain = bayer(rx, y);
            var p;

            if (what === LAKE) {
                var shift = Math.floor((push[rx] - 0.5) * (2 + d * 0.16) * SX + 64.5) - 64;
                var from = clamp(rx + shift, 0, PW - 1);
                p = arts[i][rowOff + (mat[rowOff + from] === LAKE ? from : rx)];
                var crest = (swell[rx] - 0.56) * 5 + (push[rx] - 0.5) * 1.2;
                if (crest > grain)
                    p = blend(p, paint.lake[1], 0.5);
                else if (crest < grain - 2.6)
                    p = blend(p, paint.lake[0], 0.55);

                if (shiny && s < STORM && rx >= g0 && rx < g1) {
                    var away = (rx / SX - (i ? reachX1 : reachX0)) / reach;
                    if (Math.abs(away) < 2.4) {
                        var shine = Math.exp(-away * away) * 1.02 - (glit[rx] * 0.65 + fine[rx] * 0.35) * 0.98;
                        if (shine > 0.42)
                            p = paint.glint;
                        else if (shine > 0.28)
                            p = blend(p, paint.glint, 0.6);
                        else if (shine > 0.13)
                            p = blend(p, paint.glint, 0.28);
                    }
                }
                var foam = foams[i];
                var sf = surf[idx];
                if (sf > 0 && (push[rx] + swell[rx]) * 0.5 + wild * 0.1 > 0.4 + sf * 0.055 - ebb[rx])
                    p = blend(p, foam, 0.85);
                if (wild > 0.2 && d > 3 && swell[rx] > 0.8 - wild * 0.06 && push[rx] > 0.55)
                    p = blend(p, foam, 0.6);
                for (var q = 0; q < nearCount; q++) {
                    var nb = near[q];
                    var over = lines[nb][rx] - uy;
                    if (over >= 0 && over < thick[nb]) {
                        if (push[rx] * 0.6 + swell[rx] * 0.4 > 0.34)
                            p = foam;
                    } else if (over >= 0 && over < thick[nb] * 3.2) {
                        if (push[rx] > 0.52 + over * 0.03)
                            p = blend(p, foam, 0.5);
                    } else if (over < 0 && over > -1.1 && thick[nb] > 1) {
                        p = blend(p, paint.lake[0], 0.5);
                    }
                }
            } else {
                if (uy >= wash[rx])
                    continue;
                var wOver = wash[rx] - uy;
                p = wOver < 0.8
                    ? blend(arts[i][idx], films[i], 0.7)
                    : blend(arts[i][idx], paint.lake[1], (wOver < 1.5 || push[rx] > 0.62) ? 0.7 : 0.45);
            }

            if (m.fog > 0)
                p = fogged(state, p, rx, y, grain, m.fog);
            out[idx] = dims[i] ? dimColor(p) : p;
        }
    }
}

function renderLake(state, env, clock) {
    var out = state.frameBuf;
    var m = env.mood;
    var push = state.rowPush;
    var glit = state.rowGlit;
    var fine = state.rowFine;
    var mat = state.mat;
    var bounds = state.lakeBounds;

    var art0 = ensurePainted(state, env.s0);
    var art1 = env.s1 === env.s0 ? art0 : ensurePainted(state, env.s1);
    var arts = [art0, art1];
    var scenes = [env.s0, env.s1];
    var dims = [env.dim0, env.dim1];

    var shiny = m.cover < 0.9 && (env.s0 < STORM || env.s1 < STORM);
    var foamy = m.storm > 0.3;

    for (var y = state.horizonPx; y < PH; y++) {
        var x0 = bounds[y * 2];
        var x1 = bounds[y * 2 + 1];
        if (x0 >= x1)
            continue;
        var uy = y / SY;
        var depth = uy - state.shoreY;
        var amp = Math.max(3 + depth * 0.24 + m.storm * 4, 1) * SX;
        var narrow = 1 / (7 + depth * 0.7);
        var g0 = PW;
        var g1 = 0;
        if (shiny && depth >= 0) {
            for (var si = 0; si < 2; si++) {
                if (scenes[si] < STORM) {
                    var mid = (scenes[si] === NIGHT ? env.mx : env.sx) * SX;
                    var reach = (5.2 / narrow) * SX;
                    g0 = Math.min(g0, Math.floor(mid - reach - 1));
                    g1 = Math.max(g1, Math.floor(mid + reach + 2));
                }
            }
        }
        g0 = Math.max(g0, x0);
        g1 = Math.min(g1, x1);

        noiseRow(push, x0, x1, clock * 0.25, 1 / (24.0 * SX), uy / 1.3 - clock * (0.5 + m.storm * 0.5));
        if (g0 < g1) {
            noiseRow(glit, g0, g1, -clock * 0.25, 1 / (14.0 * SX), uy / 0.8 + clock * 0.5);
            noiseRow(fine, g0, g1, 0, 0.2 / SX, uy / 0.6 - clock * 0.6);
        }

        var rowOff = y * PW;
        var pickRow = state.pick[y & 3];
        for (var x = x0; x < x1; x++) {
            var idx = rowOff + x;
            if (mat[idx] !== LAKE)
                continue;
            var i = pickRow[x & 3];
            var s = scenes[i];
            var shift = Math.floor((push[x] - 0.5) * amp + 64.5) - 64;
            var from = clamp(x + shift, 0, PW - 1);
            var p = arts[i][rowOff + (mat[rowOff + from] === LAKE ? from : x)];
            if (x >= g0 && x < g1 && s < STORM) {
                var away = (x / SX - (s === NIGHT ? env.mx : env.sx)) * narrow;
                if (Math.abs(away) < 2.6) {
                    var shine = Math.exp(-away * away) * 1.08 - (glit[x] * 0.65 + fine[x] * 0.35) * 0.98;
                    if (shine > 0.42)
                        p = state.paints[s].glint;
                    else if (shine > 0.28)
                        p = blend(p, state.paints[s].glint, 0.6);
                    else if (shine > 0.13)
                        p = blend(p, state.paints[s].glint, 0.28);
                }
            }
            if (foamy && push[x] > 0.8 && depth > 0)
                p = blend(p, 0xc4d2d6, m.storm * 0.5);
            if (m.fog > 0)
                p = fogged(state, p, x, y, bayer(x, y), m.fog);
            out[idx] = dims[i] ? dimColor(p) : p;
        }
    }
}

function fleck(state, x, y, c, a) {
    var ix = x | 0;
    var iy = y | 0;
    if (ix < 0 || ix >= PW || iy < 0 || iy >= PH)
        return;
    var idx = iy * PW + ix;
    if (state.mat[idx] === FRONT)
        return;
    state.frameBuf[idx] = blend(state.frameBuf[idx], c, a);
}

function openSky(state, x, y) {
    var ix = x | 0;
    var iy = y | 0;
    return ix >= 0 && ix < PW && iy >= 0 && iy < SKY_PX && state.mat[iy * PW + ix] === AIR;
}

function isWater(state, x, y) {
    var ix = x | 0;
    var iy = y | 0;
    return ix >= 0 && ix < PW && iy >= 0 && iy < PH && state.mat[iy * PW + ix] === LAKE;
}

function buildEnv(hours, shownHour, sunrise, sunset) {
    var t = clamp(shownHour, 0, 23.99);
    var h0 = clamp(Math.floor(t), 0, 23);
    var h1 = Math.min(h0 + 1, 23);
    var f = t - h0;
    var c0 = hours && hours[h0] ? hours[h0].code : 0;
    var c1 = hours && hours[h1] ? hours[h1].code : c0;
    var a = moodFor(c0, h0, sunrise, sunset);
    var b = moodFor(c1, h1, sunrise, sunset);
    var k = clamp((t - sunrise) / Math.max(sunset - sunrise, 1), -0.15, 1.15);
    var dark = Math.max(24 - (sunset - sunrise), 1);
    var mk = clamp((t > sunset ? t - sunset : t + 24 - sunset) / dark, 0, 1);

    return {
        hour: t,
        h0: h0,
        h1: h1,
        f: f,
        code0: c0,
        code1: c1,
        s0: sceneFor(c0, h0, sunrise, sunset),
        s1: sceneFor(c1, h1, sunrise, sunset),
        dim0: isDimmed(c0, h0, sunrise, sunset),
        dim1: isDimmed(c1, h1, sunrise, sunset),
        mood: {
            rain: mix(a.rain, b.rain, f),
            snow: mix(a.snow, b.snow, f),
            storm: mix(a.storm, b.storm, f),
            fog: mix(a.fog, b.fog, f),
            cover: mix(a.cover, b.cover, f),
            night: mix(a.night, b.night, f)
        },
        sx: 28 + 92 * Math.sin(k * Math.PI / 2),
        sy: 119 - 84 * Math.sin(k * Math.PI),
        mx: 30 + mk * 90,
        my: 74 - 24 * Math.sin(mk * Math.PI)
    };
}

function renderFrame(state, hours, shownHour, sunrise, sunset, clock, windKmh) {
    var sr = (sunrise > 0 && sunrise < 24) ? sunrise : 6.5;
    var ss = (sunset > sr && sunset < 24) ? sunset : 18.2;
    var windVal = Number.isFinite(Number(windKmh)) ? Number(windKmh) : 10;
    var windFactor = clamp(windVal / 20.0, 0.25, 2.5);
    var env = buildEnv(hours, shownHour, sr, ss);
    if (state.sunArcHigh)
        env.sy = 101 - 66 * Math.sin(clamp((env.hour - sr) / Math.max(ss - sr, 1), -0.15, 1.15) * Math.PI);

    for (var py = 0; py < 4; py++) {
        for (var px = 0; px < 4; px++)
            state.pick[py][px] = (env.f > 0 && bayer(px + 1, py + 2) < env.f) ? 1 : 0;
    }

    var m = env.mood;
    var rate = (m.fog > 0 || m.storm > 0) ? 2.5 : ((env.s0 >= STORM || env.s1 >= STORM) ? 2.0 : (m.cover >= 0.15 ? 0.6 : 0));
    var cloudTick = Math.floor(clock * rate);
    var fracBucket = Math.round(env.f * 16);
    var key = state.sceneKind + "|" + env.h0 + "|" + env.h1 + "|" + fracBucket + "|" + env.s0 + "|" + env.s1 + "|" + cloudTick + "|" + (env.dim0 ? 1 : 0) + (env.dim1 ? 1 : 0) + "|" + sr.toFixed(1) + "|" + ss.toFixed(1);

    if (state.stillKey !== key) {
        state.stillKey = key;
        renderStill(state, env, clock);
    }

    state.frameBuf.set(state.stillBuf);

    // Animated water
    if (state.waterMode === "sea")
        renderSea(state, env, clock);
    else if (state.waterMode === "lake")
        renderLake(state, env, clock);

    // Twinkling stars on clear/partly-cloudy nights
    if (env.s0 === NIGHT || env.s1 === NIGHT) {
        var stars = state.stars;
        for (var si = 0; si < stars.length; si++) {
            var st = stars[si];
            if (!state.bare[st.y * PW + st.x])
                continue;
            if (st.big) {
                fleck(state, st.x, st.y, 0xfbeec4, 1);
                fleck(state, st.x - 1, st.y, 0xfbeec4, 0.45);
                fleck(state, st.x + 1, st.y, 0xfbeec4, 0.45);
                fleck(state, st.x, st.y - 1, 0xfbeec4, 0.45);
                fleck(state, st.x, st.y + 1, 0xfbeec4, 0.45);
            } else {
                var twinkle = st.size * (0.6 + 0.4 * Math.floor(3 * Math.sin(clock * 1.2 + st.beat)) / 3);
                fleck(state, st.x, st.y, 0xfbeec4, twinkle);
            }
        }
    }

    // Subtle rippling Aurora Borealis curtains across clear starry nights (Observatory scene)
    if (state.sceneKind === "observatory" && (env.s0 === NIGHT || env.s1 === NIGHT) && m.cover < 0.5 && m.rain <= 0 && m.snow <= 0 && m.fog < 0.2) {
        var aurW = PW;
        for (var rib = 0; rib < 2; rib++) {
            for (var axA = 0; axA < aurW; axA++) {
                var uA = axA / aurW;
                var baseWave = (rib === 0 ? 31 : 22) + Math.sin(uA * 5.2 + clock * 0.28 + rib * 2.1) * 7 + Math.sin(uA * 11.4 - clock * 0.16) * 2.5;
                var bandFade = Math.sin(uA * Math.PI);
                var shimmer = 0.65 + 0.35 * Math.sin(uA * 18.0 + clock * 0.7 + rib * 1.4);
                var ribbonH = 14 + Math.round(6 * Math.sin(uA * 8.0 + clock * 0.32 + rib));
                for (var ayO = 0; ayO < ribbonH; ayO++) {
                    var ayA = Math.round(baseWave - ayO);
                    if (!openSky(state, axA, ayA))
                        continue;
                    var vU = ayO / Math.max(1, ribbonH);
                    var aInt = (1 - Math.abs(vU - 0.22) * 1.15) * bandFade * shimmer * (rib === 0 ? 0.44 : 0.28);
                    if (aInt > 0.04 && aInt > bayer(axA, ayA) * 0.42) {
                        var aurCol = vU < 0.38
                            ? blend(0x38e8a8, 0x45c8d8, vU / 0.38)
                            : blend(0x45c8d8, 0x9c68f0, (vU - 0.38) / 0.62);
                        fleck(state, axA, ayA, aurCol, clamp(aInt, 0.12, 0.46));
                    }
                }
            }
        }
    }

    // Occasional shooting stars on clear starry nights
    if ((env.s0 === NIGHT || env.s1 === NIGHT) && m.cover < 0.45 && m.rain <= 0 && m.snow <= 0 && m.fog < 0.2) {
        var mc = clock * 0.135;
        var mIdx = Math.floor(mc);
        var mp = mc - mIdx;
        if (mp < 0.12) {
            var uM = mp / 0.12;
            var mStartX = 18 + hash(mIdx, 901) * 70;
            var mStartY = 6 + hash(mIdx, 902) * 20;
            var mCurX = mStartX + uM * 26;
            var mCurY = mStartY + uM * 11;
            var mFade = Math.sin(uM * Math.PI);
            for (var mt = 0; mt <= 5; mt++) {
                var txM = mCurX - mt * 1.9;
                var tyM = mCurY - mt * 0.8;
                if (openSky(state, txM, tyM))
                    fleck(state, txM, tyM, mt === 0 ? 0xffffff : 0xfbeec4, (mt === 0 ? 0.96 : (0.78 - mt * 0.13)) * mFade);
            }
        }
    }

    // Flapping daytime birds
    if (m.night < 0.5 && m.rain <= 0 && m.snow <= 0 && m.fog < 0.5) {
        var birdCount = m.cover >= 1 ? 3 : 5;
        var birdCol = state.colors[env.s0].ink[0];
        for (var bi = 0; bi < birdCount; bi++) {
            var beat = Math.sin(clock * 5 + bi * 2);
            var flyX = Math.floor((fmodPos(clock * 1.5 + 95 + bi * 13 + hash(bi, 3) * 6, LW + 40) - 20) * SX);
            var flyY = Math.floor((50 + hash(bi, 4) * 12) * SY);
            var span = 2 + (bi % 2);
            for (var bx = -span; bx <= span; bx++) {
                var bu = Math.abs(bx) / span;
                var by = flyY - Math.round(beat * 2 * bu - 1.2 * bu * bu + (beat > 0 ? 0.8 * Math.sin(bu * Math.PI) : 0));
                if (openSky(state, flyX + bx, by))
                    fleck(state, flyX + bx, by, birdCol, 1);
            }
        }
    }

    // Rotating lighthouse beam (coast scene)
    var lampOn = state.sceneKind !== "coast" ? 0 : ((env.s0 === NIGHT || env.dim0) ? 1 : Math.max(m.fog, m.storm) * 0.7);
    if (lampOn > 0) {
        var lcx = Math.round(196.5 * SX);
        var lcy = Math.round(86.5 * SY);
        var turn = clock * 0.55;
        var side = Math.cos(turn);
        var flash = Math.pow(Math.max(0, Math.sin(turn)), 24);
        var len = Math.floor(66 * Math.abs(side) * lampOn);
        for (var j = 0; j < len; j++) {
            var lx = lcx + (side > 0 ? 1 : -1) * (j + 2);
            var wide = 0.8 + j * 0.055;
            var alpha = 0.34 * lampOn * (1 - j / Math.max(1, len));
            var wi = Math.ceil(wide);
            for (var k = -wi; k <= wi; k++) {
                if (openSky(state, lx, lcy + k) && alpha * (1.35 - Math.abs(k) / wide) > bayer(lx, lcy + k) * 0.42)
                    fleck(state, lx, lcy + k, 0xffeeb8, 0.32);
            }
        }
        var rad = 2 + 4.5 * flash;
        var ri = Math.ceil(rad);
        for (var gy = -ri; gy <= ri; gy++) {
            for (var gx = -ri; gx <= ri; gx++) {
                var q = 1 - Math.hypot(gx, gy) / rad;
                if (q > 0 && q * (0.55 + flash) > bayer(lcx + gx, lcy + gy))
                    fleck(state, lcx + gx, lcy + gy, 0xfff3c4, 0.38 + 0.5 * flash * q);
            }
        }
    }

    // Periodic forked lightning during thunderstorms
    var lBeat = Math.floor(clock * 5);
    if (m.storm > 0.6 && hash(lBeat, 77) > 0.96) {
        var fBuf = state.frameBuf;
        var fMat = state.mat;
        for (var fi = 0; fi < PIXELS; fi++) {
            if (fMat[fi] !== FRONT)
                fBuf[fi] = blend(fBuf[fi], 0xd5e2f0, fMat[fi] === AIR ? 0.42 : 0.22);
        }
        var boltX = Math.floor((95 + hash(lBeat, 5) * 45) * SX);
        var lean = 0;
        var boltTop = Math.floor(30 * SY);
        var boltEnd = Math.floor(118 * SY);
        for (var boltY = boltTop; boltY < boltEnd; boltY++) {
            if (boltY % 4 === 0)
                lean = (hash(boltX, boltY) - 0.5) * 2.2;
            boltX = clamp(boltX + lean, 3, PW - 4);
            for (var bj = -1; bj <= 1; bj++) {
                if (openSky(state, boltX + bj, boltY))
                    fleck(state, boltX + bj, boltY, 0xffffff, bj === 0 ? 1 : 0.32);
            }
            if (hash(boltY, Math.floor(boltX)) > 0.92) {
                var fpx = boltX;
                var fSide = hash(Math.floor(boltX), boltY) > 0.5 ? 1 : -1;
                for (var fj = 0; fj < 14; fj++) {
                    fpx += fSide * (0.4 + (hash(boltY, fj >> 1) - 0.3) * 1.1);
                    if (openSky(state, fpx, boltY + fj))
                        fleck(state, fpx, boltY + fj, 0xffffff, 0.9 - fj * 0.045);
                }
            }
        }
    }

    // Bitter-orange (Naranj) fruits on courtyard citrus trees (scene-lit, not glowing lamps)
    if (state.fruits && state.fruits.length > 0) {
        var fCol = 0xe87b22;
        if (env.s0 === NIGHT || env.dim0)
            fCol = 0x5e3418;
        else if (env.s0 === DUSK)
            fCol = 0xc45620;
        else if (env.s0 === STORM || env.s0 === RAIN)
            fCol = 0x8f5126;
        else if (env.s0 === SNOW)
            fCol = 0xc97b42;
        else if (env.s0 === FOG)
            fCol = 0xb8845a;
        for (var fru = 0; fru < state.fruits.length; fru++) {
            var fr = state.fruits[fru];
            var fxP = Math.round(fr.lx * SX);
            var fyP = Math.round(fr.ly * SY);
            fleck(state, fxP, fyP, fCol, 0.95);
            if (env.s0 !== NIGHT && !env.dim0)
                fleck(state, fxP, fyP - 1, blend(fCol, 0xffd08a, 0.35), 0.35);
        }
    }

    // Animated courtyard marble fountain (Bahra) water jet & arcing streams
    if (state.fountains && state.fountains.length > 0) {
        var isSnowF = env.s0 === SNOW || env.s1 === SNOW;
        var jetCol = (env.s0 === NIGHT || env.dim0) ? 0x9fc2dc : (isSnowF ? 0xdcebf5 : 0xeffaff);
        for (var fti = 0; fti < state.fountains.length; fti++) {
            var ft = state.fountains[fti];
            var ftx = Math.round(ft.lx * SX);
            var fty = Math.round(ft.ly * SY);
            var plumeH = isSnowF ? 4 : (6 + Math.round(Math.sin(clock * 6.0) * 0.8));
            // Vertical central plume
            for (var pyJ = 0; pyJ < plumeH; pyJ++) {
                var aJ = (0.85 - pyJ / (plumeH + 2)) * (0.78 + 0.22 * Math.sin(clock * 11 - pyJ * 1.4));
                fleck(state, ftx, fty - pyJ, jetCol, aJ);
            }
            // Sparkling crown droplet
            fleck(state, ftx, fty - plumeH, 0xffffff, 0.72 + 0.2 * Math.sin(clock * 9));
            if (!isSnowF) {
                // Two symmetric arching water streams falling back into the octagonal basin
                for (var sideF = -1; sideF <= 1; sideF += 2) {
                    for (var stF = 1; stF <= 6; stF++) {
                        var tF = stF / 6.0;
                        var axF = ftx + sideF * Math.round(tF * 5.2);
                        var ayF = fty - plumeH + 1 + Math.round(tF * tF * (plumeH + 6.5));
                        var pulse = 0.55 + 0.35 * Math.sin(clock * 12 - stF * 1.5);
                        fleck(state, axF, ayF, jetCol, pulse);
                    }
                    // Tiny splash sparkle where stream hits basin
                    if (Math.sin(clock * 10 + sideF) > 0.1)
                        fleck(state, ftx + sideF * 5, fty + 7, 0xffffff, 0.65);
                }
            }
        }
    }

    // Warm flickering Bayer-dithered lantern glow halos (forest & Old Damascus)
    if (state.lanterns && state.lanterns.length > 0) {
        var glowOn = (env.s0 === NIGHT || env.s1 === NIGHT || env.s0 === DUSK || env.s1 === DUSK || env.dim0 || m.fog > 0.25 || m.storm > 0.25 || m.rain > 0.25) ? 1.0 : 0.0;
        if (env.s0 === GOLDEN || env.s1 === GOLDEN)
            glowOn = Math.max(glowOn, 0.42);
        if (glowOn > 0) {
            var haloColor = 0xffcf6a;
            var coreColor = 0xfff0b8;
            for (var li = 0; li < state.lanterns.length; li++) {
                var lan = state.lanterns[li];
                var lpx = Math.round(lan.lx * SX);
                var lpy = Math.round(lan.ly * SY);
                var flick = 0.88 + 0.12 * Math.sin(clock * 6.5 + lan.phase);
                var lrad = Math.round(lan.radius * SX * flick);
                var lri = Math.ceil(lrad);
                for (var lgy = -lri; lgy <= lri; lgy++) {
                    for (var lgx = -lri; lgx <= lri; lgx++) {
                        var pxL = lpx + lgx;
                        var pyL = lpy + lgy;
                        if (pxL < 0 || pxL >= PW || pyL < 0 || pyL >= PH)
                            continue;
                        if (state.mat[pyL * PW + pxL] === FRONT)
                            continue;
                        var dist = Math.hypot(lgx, lgy) / Math.max(1, lrad);
                        if (dist >= 1)
                            continue;
                        var fall = (1 - dist) * (1 - dist) * glowOn;
                        if (fall > bayer(pxL, pyL) * 0.65)
                            fleck(state, pxL, pyL, dist < 0.3 ? coreColor : haloColor, dist < 0.3 ? 0.58 * glowOn : 0.28 * fall);
                    }
                }
                // Wet cobblestone golden reflections under lanterns during rain in Damascus
                if (state.sceneKind === "damascus" && m.rain > 0) {
                    var refLen = Math.floor((14 + m.rain * 16) * SY);
                    for (var ry = 3; ry < refLen; ry++) {
                        var refY = lpy + ry;
                        if (refY >= PH)
                            break;
                        var shimmer = Math.sin(clock * 7 + ry * 1.4 + lan.phase);
                        for (var rx = -1; rx <= 1; rx++) {
                            var refX = lpx + rx + (shimmer > 0.35 ? 1 : (shimmer < -0.35 ? -1 : 0));
                            if (refX >= 0 && refX < PW && state.mat[refY * PW + refX] === SAND)
                                fleck(state, refX, refY, rx === 0 ? coreColor : haloColor, (1 - ry / refLen) * 0.56 * m.rain);
                        }
                    }
                }
            }
        }
    }

    // Rising chimney smoke puffs (forest cabin)
    if (state.chimneys && state.chimneys.length > 0) {
        var smokeCol = (env.s0 === NIGHT || env.dim0) ? 0x6b7c94 : 0xe4e8ea;
        for (var chi = 0; chi < state.chimneys.length; chi++) {
            var ch = state.chimneys[chi];
            for (var pf = 0; pf < 7; pf++) {
                var age = fmodPos(clock * 0.24 + pf / 7.0, 1.0);
                var sxP = (ch.lx + age * (8 + 14 * windFactor) + Math.sin(clock * 1.8 + pf) * (1.2 + age * 2)) * SX;
                var syP = (ch.ly - age * 24) * SY;
                var pr = 0.8 + age * 2.2;
                var pri = Math.ceil(pr);
                var pa = (1 - age) * 0.48;
                for (var pyP = -pri; pyP <= pri; pyP++) {
                    for (var pxP = -pri; pxP <= pri; pxP++) {
                        var dP = Math.hypot(pxP, pyP);
                        if (dP <= pr && pa * (1 - dP / (pr + 0.5)) > bayer(Math.floor(sxP + pxP), Math.floor(syP + pyP)) * 0.55)
                            fleck(state, sxP + pxP, syP + pyP, smokeCol, pa);
                    }
                }
            }
        }
    }

    // Drifting golden fireflies over the forest clearing & stream at dusk/night
    if (state.sceneKind === "forest" && (env.s0 === NIGHT || env.s0 === DUSK || env.dim0) && m.rain <= 0 && m.snow <= 0 && m.storm <= 0) {
        for (var ff = 0; ff < 12; ff++) {
            var fx = (34 + hash(ff, 601) * 124 + Math.sin(clock * (0.45 + hash(ff, 602) * 0.35) + ff * 1.7) * 9) * SX;
            var fy = (126 + hash(ff, 603) * 34 + Math.cos(clock * (0.6 + hash(ff, 604) * 0.3) + ff * 2.3) * 5) * SY;
            var blink = Math.max(0, Math.sin(clock * (1.8 + hash(ff, 605) * 1.6) + ff * 3.1));
            if (blink > 0.2)
                fleck(state, fx, fy, blink > 0.72 ? 0xfff5b8 : 0xe8c456, 0.35 + blink * 0.6);
        }
    }

    // Drifting seasonal petals & leaves scaled by live wind speed
    if (m.snow <= 0 && m.storm < 0.5) {
        var petalCount = 0;
        var petalA = 0xffffff;
        var petalB = 0xffffff;
        if (state.sceneKind === "kyoto") {
            petalCount = 14;
            petalA = (env.s0 === NIGHT || env.dim0) ? 0xb484a6 : 0xffc8dc;
            petalB = (env.s0 === NIGHT || env.dim0) ? 0x865c7a : 0xf29cb8;
        } else if (state.sceneKind === "damascus" || state.sceneKind === "house") {
            petalCount = 6;
            petalA = (env.s0 === NIGHT || env.dim0) ? 0xc2bea8 : 0xfff8e8;
            petalB = (env.s0 === NIGHT || env.dim0) ? 0x9b9682 : 0xe5dec9;
        } else if (state.sceneKind === "forest" && m.night < 0.4) {
            petalCount = 7;
            petalA = 0xd49a4a;
            petalB = 0x7ca658;
        }
        for (var pt = 0; pt < petalCount; pt++) {
            var pSpeed = 0.045 + hash(pt, 951) * 0.03;
            var pAge = fmodPos(hash(pt, 952) + clock * pSpeed, 1.0);
            var driftX = clock * (4.5 + 9.0 * windFactor) + Math.sin(clock * 1.4 + pt * 2.1) * 6;
            var pX = fmodPos(hash(pt, 953) * PW + driftX, PW);
            var pY = fmodPos(30 + hash(pt, 954) * 60 + pAge * (PH - 24) + Math.cos(clock * 1.8 + pt) * 2.2, PH - 4);
            var pAlpha = (env.s0 === NIGHT || env.dim0) ? 0.62 : 0.9;
            fleck(state, pX, pY, (pt & 1) ? petalB : petalA, pAlpha);
        }
    }

    // Rain streaks, splashes, and water ripples
    if (m.rain > 0) {
        var wind = 0.22 + m.rain * 0.12 + m.storm * 0.3 + clamp((windFactor - 0.5) * 0.18, 0, 0.32);
        var dimmer = env.dim0 ? 0.6 : 1;
        var rainCount = Math.floor(18 + m.rain * 95);
        for (var ri2 = 0; ri2 < rainCount; ri2++) {
            var nearL = (ri2 % 8 === 0) ? 2 : ((ri2 % 8 < 4) ? 1 : 0);
            var rp = hash(ri2, 1) + clock * (0.8 + nearL * 0.35 + hash(ri2, 2) * 0.3) * (0.75 + m.rain * 0.4);
            var rq = rp - Math.floor(rp);
            var rlen = Math.max(2, Math.floor((2.5 + nearL * 2 + (ri2 % 2)) * (0.55 + m.rain * 0.6)));
            var ry = rq * (PH + 14) - 14;
            var rx = hash(ri2, Math.floor(rp) + 9) * (PW + PH * wind) - rq * PH * wind;
            var ra = (nearL === 2 ? 0.65 : (nearL ? 0.42 : 0.25)) * dimmer;
            for (var rj = 0; rj < rlen; rj++)
                fleck(state, rx - rj * wind, ry + rj, 0xdfe9ec, ra * (0.45 + 0.55 * rj / rlen));
        }
        var splashCount = Math.floor(m.rain * 22);
        for (var sp = 0; sp < splashCount; sp++) {
            var spp = hash(sp, 12) + clock * 2.6;
            var spq = spp - Math.floor(spp);
            if (spq > 0.7)
                continue;
            var sx2 = Math.floor(14 + hash(sp, Math.floor(spp) + 21) * (PW - 28));
            var sy2 = state.skyline[sx2];
            var sm = state.mat[sy2 * PW + sx2];
            if (sm === FAR || sm === HILL || sm === LAKE)
                continue;
            var sr2 = Math.floor(spq * 2.2);
            fleck(state, sx2 - sr2, sy2 - 1, 0xe6eef0, 0.6 * dimmer);
            fleck(state, sx2 + sr2, sy2 - 1, 0xe6eef0, 0.6 * dimmer);
        }
        var ringCount = state.waterMode === "none" ? 0 : Math.floor(3 + m.rain * 14);
        for (var rc = 0; rc < ringCount; rc++) {
            var rcp = hash(rc, 6) + clock * 0.9;
            var rcq = rcp - Math.floor(rcp);
            var rad2 = 1 + rcq * 4.5;
            var rcx = hash(rc, Math.floor(rcp) + 50) * PW;
            var rcyBase = state.sceneKind === "castle" ? 161 : (state.sceneKind === "forest" ? 144 : ((state.sceneKind === "house" || state.sceneKind === "observatory") ? 149 : (state.sceneKind === "kyoto" ? 148 : 131)));
            var rcySpan = state.sceneKind === "castle" ? 17 : (state.sceneKind === "forest" ? 22 : (state.sceneKind === "house" ? 16 : (state.sceneKind === "observatory" ? 18 : (state.sceneKind === "kyoto" ? 20 : 31))));
            var rcy = rcyBase * SY + hash(rc, Math.floor(rcp) + 80) * rcySpan * SY;
            for (var ang = 0; ang < 16; ang++) {
                var a2 = ang * 0.3927;
                var wx = Math.floor(rcx + rad2 * Math.cos(a2));
                var wy = Math.floor(rcy + rad2 * 0.32 * Math.sin(a2));
                if (isWater(state, wx, wy))
                    fleck(state, wx, wy, 0xcfdde0, (1 - rcq) * 0.75 * dimmer);
            }
        }
    }

    // Multi-size drifting snowflakes
    if (m.snow > 0) {
        var snowCount = Math.floor(m.snow * 110);
        for (var sn = 0; sn < snowCount; sn++) {
            var srSz = (sn % 14 === 0) ? 2 : 1;
            var sp2 = fmodPos(hash(sn, 1) + clock * (0.045 + srSz * 0.025 + hash(sn, 2) * 0.025), 1);
            var snx = fmodPos(hash(sn, 9) * PW + Math.sin(clock * 0.7 + sn) * 2.5 * srSz - sp2 * 14 * m.snow, PW);
            var sny = sp2 * PH;
            if (srSz === 2) {
                fleck(state, snx, sny, 0xffffff, 0.95);
                fleck(state, snx + 1, sny, 0xffffff, 0.65);
                fleck(state, snx, sny + 1, 0xffffff, 0.65);
            } else {
                fleck(state, snx, sny, 0xffffff, (sn % 3 === 0) ? 0.85 : 0.6);
            }
        }
    }
}

// Dirty-pixel color-bucketed horizontal run-length painter for Qt6 QML Canvas.
// Avoids fragile CanvasImageData / putImageData paths, minimizes fillStyle switches,
// and on incremental ticks paints only pixels that changed since the previous frame.
function paintCanvasRLE(state, ctx, forceFull) {
    var buf = state.frameBuf;
    var prev = state._prevBuf;
    var incremental = !forceFull && prev && prev.length === buf.length;
    var buckets = Object.create(null);

    if (incremental) {
        var uniqueInc = 0;
        for (var iy = 0; iy < PH; iy++) {
            var iRowOff = iy * PW;
            var ix = 0;
            while (ix < PW) {
                var iCol = buf[iRowOff + ix] & 0xffffff;
                if (iCol === (prev[iRowOff + ix] & 0xffffff)) {
                    ix += 1;
                    continue;
                }
                var iEnd = ix + 1;
                while (iEnd < PW
                    && (buf[iRowOff + iEnd] & 0xffffff) === iCol
                    && (buf[iRowOff + iEnd] & 0xffffff) !== (prev[iRowOff + iEnd] & 0xffffff)) {
                    iEnd += 1;
                }
                var iArr = buckets[iCol];
                if (iArr === undefined) {
                    iArr = [];
                    buckets[iCol] = iArr;
                    uniqueInc += 1;
                }
                iArr.push(ix, iy, iEnd - ix);
                ix = iEnd;
            }
        }
        var incRuns = 0;
        var incKeys = Object.keys(buckets);
        for (var ii = 0; ii < incKeys.length; ii++) {
            var iKey = incKeys[ii];
            var iRuns = buckets[iKey];
            ctx.fillStyle = hexCached(iKey | 0);
            for (var ik = 0; ik < iRuns.length; ik += 3)
                ctx.fillRect(iRuns[ik], iRuns[ik + 1], iRuns[ik + 2], 1);
            incRuns += iRuns.length / 3;
        }
        prev.set(buf);
        return { colors: uniqueInc, runs: incRuns };
    }

    var counts = Object.create(null);
    var bgCol = 0;
    var bgCount = -1;
    var uniqueCount = 0;

    for (var y = 0; y < PH; y++) {
        var rowOff = y * PW;
        var x = 0;
        while (x < PW) {
            var col = buf[rowOff + x] & 0xffffff;
            var runEnd = x + 1;
            while (runEnd < PW && (buf[rowOff + runEnd] & 0xffffff) === col)
                runEnd += 1;
            var runLen = runEnd - x;
            var arr = buckets[col];
            if (arr === undefined) {
                arr = [];
                buckets[col] = arr;
                counts[col] = 0;
                uniqueCount += 1;
            }
            arr.push(x, y, runLen);
            var nextCount = counts[col] + runLen;
            counts[col] = nextCount;
            if (nextCount > bgCount) {
                bgCount = nextCount;
                bgCol = col;
            }
            x = runEnd;
        }
    }

    ctx.fillStyle = hexCached(bgCol);
    ctx.fillRect(0, 0, PW, PH);

    var drawnRuns = 1;
    var keys = Object.keys(buckets);
    for (var i = 0; i < keys.length; i++) {
        var key = keys[i];
        var numCol = key | 0;
        if (numCol === bgCol)
            continue;
        var runs = buckets[key];
        ctx.fillStyle = hexCached(numCol);
        for (var k = 0; k < runs.length; k += 3)
            ctx.fillRect(runs[k], runs[k + 1], runs[k + 2], 1);
        drawnRuns += runs.length / 3;
    }

    if (!state._prevBuf || state._prevBuf.length !== buf.length)
        state._prevBuf = new Uint32Array(buf.length);
    state._prevBuf.set(buf);
    return { colors: uniqueCount, runs: drawnRuns };
}

// Upstream ravenZ3/pixel-weather (0e442b9, MIT) 24-hour bar chart painter.
// Draws rounded-top vertical bars with a dip around shownHour and (x + y) & 1
// checkerboard dithering for rain/snow hours.
function paintForecastBars(ctx, width, height, hours, shownHour, sunrise, sunset, pastHex, futureHex) {
    ctx.clearRect(0, 0, width, height);
    var count = 24;
    var lo = 1e9;
    var hi = -1e9;
    var hasHours = Array.isArray(hours) && hours.length === count;
    if (hasHours) {
        for (var k = 0; k < count; k++) {
            var tv = Number(hours[k].temp);
            if (Number.isFinite(tv)) {
                if (tv < lo) lo = tv;
                if (tv > hi) hi = tv;
            }
        }
    }
    if (!Number.isFinite(lo) || !Number.isFinite(hi) || lo > hi) {
        lo = 8;
        hi = 18;
    }
    var span = Math.max(4, hi - lo);
    var sr = (sunrise > 0 && sunrise < 24) ? sunrise : 6.5;
    var ss = (sunset > sr && sunset < 24) ? sunset : 18.2;

    for (var i = 0; i < count; i++) {
        var colStart = Math.round((i * width) / count);
        var colEnd = Math.round(((i + 1) * width) / count);
        var barW = Math.max(2, colEnd - colStart - (i < count - 1 ? 3 : 0));
        var hTemp = hasHours ? Number(hours[i].temp) : 12;
        var hCode = hasHours ? Number(hours[i].code) : 0;
        var m = moodFor(hCode, i, sr, ss);
        var isWet = m.rain > 0 || m.snow > 0;
        var frac = clamp((hTemp - lo) / span, 0, 1);
        var rawH = 5 + frac * 18;
        var dip = smooth((Math.abs(i - shownHour) - 0.55) / 1.3);
        var barH = Math.round(rawH * dip);
        if (barH <= 0)
            continue;

        var topY = height - barH;
        ctx.fillStyle = i < shownHour ? pastHex : futureHex;

        if (!isWet) {
            if (barH > 4 && barW > 2) {
                ctx.fillRect(colStart + 1, topY, barW - 2, 1);
                ctx.fillRect(colStart, topY + 1, barW, barH - 1);
            } else {
                ctx.fillRect(colStart, topY, barW, barH);
            }
        } else {
            // Upstream checkerboard dots for rainy/snowy hours on a 2px-like crisp grid
            for (var y = topY; y < height; y++) {
                var xBegin = (barH > 4 && y === topY && barW > 2) ? 1 : 0;
                var xLimit = (barH > 4 && y === topY && barW > 2) ? (barW - 1) : barW;
                var rowPar = (y >> 1) & 1;
                var runStart = -1;
                for (var dx = xBegin; dx < xLimit; dx++) {
                    var px = colStart + dx;
                    var dotOn = (((px >> 1) + rowPar) & 1) === 1;
                    if (dotOn) {
                        if (runStart < 0)
                            runStart = px;
                    } else if (runStart >= 0) {
                        ctx.fillRect(runStart, y, px - runStart, 1);
                        runStart = -1;
                    }
                }
                if (runStart >= 0)
                    ctx.fillRect(runStart, y, (colStart + xLimit) - runStart, 1);
            }
        }
    }
}

// Upstream ravenZ3/pixel-weather (0e442b9, MIT) exact weather icon geometry,
// including the updated storm bolt, 6-arm barbed snowflake, teardrop, wavy fog,
// puffy cloud, crescent moon, and sun disc.
function paintWeatherIcon(ctx, width, height, code, hour, sunrise, sunset, inkHex, stormHex) {
    ctx.clearRect(0, 0, width, height);
    var sr = (sunrise > 0 && sunrise < 24) ? sunrise : 6.5;
    var ss = (sunset > sr && sunset < 24) ? sunset : 18.2;
    var m = moodFor(code, hour, sr, ss);
    ctx.fillStyle = m.storm > 0 ? stormHex : inkHex;

    var arm = Math.PI / 3;
    var cx = width * 0.5;
    var cy = height * 0.52;
    var scaleX = 24 / Math.max(1, width);
    var scaleY = 22 / Math.max(1, height);

    for (var py = 0; py < height; py++) {
        var y = (py + 0.5 - cy) * scaleY;
        var runStart = -1;
        for (var px = 0; px < width; px++) {
            var x = (px + 0.5 - cx) * scaleX;
            var d = Math.hypot(x, y);
            var on = false;

            if (m.snow > 0) {
                var a = Math.atan2(y, x);
                var k = a - arm * Math.round(a / arm);
                var u = d * Math.cos(k);
                var v = Math.abs(d * Math.sin(k));
                on = u < 9.5 && (v < 0.65 || (u > 4 && Math.abs(u - 5.2 - v) < 0.6 && v < 2.8) || (u > 7 && Math.abs(u - 7.4 - v) < 0.55 && v < 1.6));
            } else if (m.storm > 0) {
                on = (y > -11 && y < 1.6 && x > -5 - y * 0.45 && x < 2.6 - y * 0.45)
                    || (y > -1.6 && y < 11 && x > 0.5 - (y + 1.5) * 0.55 && x < 7 - (y + 1.5) * 0.9);
            } else if (m.rain > 0) {
                on = y > -1
                    ? Math.hypot(x, y - 1) < 7.4
                    : (y > -11.5 && Math.abs(x) < 7.4 * Math.pow((y + 11.5) / 10.5, 1.15));
            } else if (m.fog > 0) {
                var fk = y + 6 - 0.9 * Math.sin(x * 0.55);
                var frow = Math.round(fk / 4);
                on = frow >= 0 && frow <= 3
                    && Math.abs(fk - frow * 4) < 0.95
                    && Math.abs(x + ((frow % 2) ? 1.5 : -1)) < 8.5 - ((frow === 0 || frow === 3) ? 2.5 : 0);
            } else if (m.cover >= 1) {
                on = y <= 5 && (
                    Math.hypot(x + 5, y - 1) < 4.6
                    || Math.hypot(x - 5, y - 1) < 4.6
                    || Math.hypot(x, y + 2) < 6.2
                    || (y > 1 && Math.abs(x) < 5)
                );
            } else if (m.night > 0) {
                on = d < 8.6 && Math.hypot(x - 4, y + 3) > 7.4;
            } else {
                on = d < 8.6;
            }

            if (on) {
                if (runStart < 0)
                    runStart = px;
            } else if (runStart >= 0) {
                ctx.fillRect(runStart, py, px - runStart, 1);
                runStart = -1;
            }
        }
        if (runStart >= 0)
            ctx.fillRect(runStart, py, width - runStart, 1);
    }
}
