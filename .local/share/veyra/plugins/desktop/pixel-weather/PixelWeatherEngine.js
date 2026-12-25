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

// ---------- per-instance engine state ----------
function createState() {
    var artList = [];
    for (var i = 0; i < SCENES; i++)
        artList.push(null);

    var state = {
        sceneKind: "",
        isCastle: false,
        horizonPx: SEA_PX,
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

    // Precompute deterministic starfield for 144x112 night skies.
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
    state.stars = stars;

    setScene(state, "coast");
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

function setScene(state, kind) {
    var wantCastle = String(kind || "").toLowerCase() === "castle";
    var normKind = wantCastle ? "castle" : "coast";
    if (state.sceneKind === normKind)
        return;

    state.sceneKind = normKind;
    state.isCastle = wantCastle;
    state.horizonPx = wantCastle ? Math.floor(143 * SY) : SEA_PX;
    state.colors = cloneColors(COLORS_BASE);
    state.paints = clonePaints(PAINTS_BASE);
    state.mat.fill(AIR);
    state.tone.fill(0);
    state.surf.fill(0);
    state.stillKey = "";
    state.lastCloudCover = -1;
    state.lastCloudDrift = -1;
    for (var i = 0; i < SCENES; i++)
        state.art[i] = null;

    if (!wantCastle) {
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
    } else {
        buildCastle(state);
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
    var isCastle = state.isCastle;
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
                if (!isCastle) {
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
                    Math.floor(SHORE_PX * 2 - 1 - j - (ly - SHORE) * 3.2 * SY),
                    Math.floor(60 * SY)
                );
                if (from >= j)
                    from = Math.max(0, j - 1);
                var ln = noise(lx / 14, ly / 1.1) * 0.62 + noise(lx / 4.5, ly / 0.8 + 9) * 0.38;
                var base = (ln > 0.6 ? 0.75 : (ln > 0.54 ? 0.55 : (ln > 0.46 ? 0.34 : 0.08))) + 0.12 * (1 - (ly - 143) / 38);
                c = blend(p.lake[0], p.lake[1], Math.floor(clamp(base, 0, 0.99) * 6 + grain * 0.8) / 6);
                if (ly >= SHORE && from >= 0 && from < j && mat[from * PW + i] !== AIR && ln < 0.6)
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
                var low = Math.exp(-Math.pow((ly - (isCastle ? 151 : 126)) / 7, 2)) * (0.55 + fbm(lx / 24, ly / 4) * 0.8);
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
    var center = state.isCastle ? 146 : 134;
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
        var depth = uy - SHORE;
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

function renderFrame(state, hours, shownHour, sunrise, sunset, clock) {
    var sr = (sunrise > 0 && sunrise < 24) ? sunrise : 6.5;
    var ss = (sunset > sr && sunset < 24) ? sunset : 18.2;
    var env = buildEnv(hours, shownHour, sr, ss);
    if (state.isCastle)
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
    if (state.isCastle)
        renderLake(state, env, clock);
    else
        renderSea(state, env, clock);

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
    var lampOn = state.isCastle ? 0 : ((env.s0 === NIGHT || env.dim0) ? 1 : Math.max(m.fog, m.storm) * 0.7);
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

    // Rain streaks, splashes, and water ripples
    if (m.rain > 0) {
        var wind = 0.22 + m.rain * 0.12 + m.storm * 0.3;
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
        var ringCount = Math.floor(3 + m.rain * 14);
        for (var rc = 0; rc < ringCount; rc++) {
            var rcp = hash(rc, 6) + clock * 0.9;
            var rcq = rcp - Math.floor(rcp);
            var rad2 = 1 + rcq * 4.5;
            var rcx = hash(rc, Math.floor(rcp) + 50) * PW;
            var rcy = (state.isCastle ? 161 : 131) * SY + hash(rc, Math.floor(rcp) + 80) * (state.isCastle ? 17 : 31) * SY;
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

// Color-bucketed horizontal run-length painter for Qt6 QML Canvas.
// Avoids fragile CanvasImageData / putImageData paths and minimizes fillStyle switches.
function paintCanvasRLE(state, ctx) {
    var buf = state.frameBuf;
    var buckets = Object.create(null);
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
