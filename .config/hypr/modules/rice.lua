-- Rice extras: gradient borders, dimming, extra animations, gestures,
-- dropdown terminal and app -> workspace placement.
-- Loaded last from hyprland.lua. Remove the require line to disable it all.

local home = os.getenv("HOME") or ""
local configHome = os.getenv("XDG_CONFIG_HOME")
if not configHome or configHome == "" then
    configHome = home .. "/.config"
end
local ok, colors = pcall(dofile, configHome .. "/hypr/colors.local.lua")
if not ok or type(colors) ~= "table" then
    colors = require("colors")
end

local veyraPrefs = require("veyra_prefs")
local glowEnabled = veyraPrefs.shadow_glow_enabled
if glowEnabled == nil then
    glowEnabled = true
end
local glowMode = veyraPrefs.shadow_glow_mode or "accent"
local glowOpacity = tonumber(veyraPrefs.shadow_glow_opacity) or 80
if glowOpacity < 5 then glowOpacity = 5 end
if glowOpacity > 100 then glowOpacity = 100 end

local function withAlpha(colorStr, pct)
    local hex = tostring(colorStr or ""):match("([0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F][0-9a-fA-F]+)")
    if not hex or #hex < 6 then
        return colors.accent_alpha
    end
    local rgb = hex:sub(1, 6)
    local a = math.floor((pct / 100) * 255 + 0.5)
    return string.format("rgba(%s%02x)", rgb, a)
end

local baseGlow = (glowMode == "complementary") and colors.accent_complementary or colors.accent
local activeShadowColor = glowEnabled and withAlpha(baseGlow, glowOpacity) or colors.shadow

local validShaders = {
    vibrance = true,
    bloom = true,
    ["film-grain"] = true,
    crt = true,
    warm = true,
}
local function readableFile(path)
    local f = io.open(path, "r")
    if not f then
        return false
    end
    f:close()
    return true
end
local shaderName = veyraPrefs.screen_shader or "none"
local candidateShader = validShaders[shaderName] and (configHome .. "/hypr/shaders/" .. shaderName .. ".glsl") or ""
local shaderPath = (candidateShader ~= "" and readableFile(candidateShader)) and candidateShader or ""

local borderStyle = veyraPrefs.border_style or "gradient"
local borderAngle = tonumber(veyraPrefs.border_angle)
if borderAngle == nil then borderAngle = 45 end
if borderAngle < 0 then borderAngle = 0 end
if borderAngle > 360 then borderAngle = 360 end

local activeBorderConfig
if borderStyle == "accent" then
    activeBorderConfig = colors.accent_alpha
elseif borderStyle == "complementary" then
    activeBorderConfig = colors.accent_complementary_alpha
elseif borderStyle == "subtle" then
    activeBorderConfig = colors.border_alpha
else
    activeBorderConfig = {
        colors = { colors.accent_alpha, colors.accent_complementary_alpha },
        angle = borderAngle,
    }
end

-- ## Look -------------------------------------------------------------------
hl.config({
    general = {
        ["col.active_border"] = activeBorderConfig,
    },
    decoration = {
        screen_shader = shaderPath,
        shadow = {
            color = activeShadowColor,
            color_inactive = colors.shadow,
        },
    },
})

-- ## Animations & Blur Variant (Hyprland 0.57+) -----------------------------
local animCurve = veyraPrefs.anim_curve or "overshot"
local animWinStyle = veyraPrefs.anim_window_style or "popin 80%"
local animWsStyle = veyraPrefs.anim_workspace_style or "slide"
local animSpecialStyle = veyraPrefs.anim_special_style or "slidevert"
local animLayerStyle = veyraPrefs.anim_layer_style or "popin 90%"
local animSpeedFactor = tonumber(veyraPrefs.anim_speed_factor) or 1.0
if animSpeedFactor < 0.2 then animSpeedFactor = 0.2 end
if animSpeedFactor > 3.0 then animSpeedFactor = 3.0 end

local borderSpin = veyraPrefs.anim_border_spin
if borderSpin == nil then borderSpin = true end
local borderSpeed = tonumber(veyraPrefs.anim_border_speed) or 60
local layersAnim = veyraPrefs.anim_layers
if layersAnim == nil then layersAnim = true end

-- Hyprland 0.57 blur variants (0=kawase .. 10=haze)
local blurVariantMap = {
    kawase = 0,
    frost = 1,
    ripple = 2,
    drops = 3,
    water = 4,
    fluid_jar = 5,
    prism = 6,
    heat_shimmer = 7,
    acrylic = 8,
    aurora = 9,
    haze = 10,
}
local blurVariantName = tostring(veyraPrefs.blur_variant or "kawase")
local blurVariantId = blurVariantMap[blurVariantName] or 0

-- Battery-aware eye candy: any `hyprctl reload` on battery (wallpaper change,
-- settings change) would otherwise undo Veyra's eco rules. Respect Veyra's
-- `autoBatteryEyeCandy` setting (defaults to true) when unplugged.
local function onBattery()
    for _, name in ipairs({ "AC", "ACAD", "ADP0", "ADP1", "AC0" }) do
        local f = io.open("/sys/class/power_supply/" .. name .. "/online", "r")
        if f then
            local v = f:read("*l")
            f:close()
            return v == "0"
        end
    end
    return false
end
local function readEcoSettings()
    local stateHome = os.getenv("XDG_STATE_HOME")
    if not stateHome or stateHome == "" then
        stateHome = home .. "/.local/state"
    end
    local f = io.open(stateHome .. "/veyra/settings_prefs.json", "r")
    if not f then
        return true, "balanced"
    end
    local raw = f:read("*a") or ""
    f:close()
    local enabled = raw:match('"autoBatteryEyeCandy"%s*:%s*(%a+)') ~= "false"
    local level = raw:match('"autoBatteryEcoLevel"%s*:%s*"([^"]+)"') or "balanced"
    return enabled, level
end
local ecoEnabled, ecoLevel = readEcoSettings()
if onBattery() and ecoEnabled then
    borderSpin = false
    blurVariantId = 0
    if ecoLevel == "light" then
        hl.config({ decoration = { blur = { passes = 1, variant = 0 }, screen_shader = "" } })
    elseif ecoLevel == "max" then
        hl.config({ decoration = { blur = { enabled = false, variant = 0 }, shadow = { enabled = false }, dim_inactive = false, screen_shader = "" } })
    else
        hl.config({ decoration = { blur = { enabled = false, variant = 0 }, screen_shader = "" } })
    end
elseif blurVariantId ~= 0 then
    hl.config({ decoration = { blur = { variant = blurVariantId } } })
end

local function scaledSpeed(base)
    local s = math.floor((base / animSpeedFactor) + 0.5)
    if s < 1 then s = 1 end
    if s > 20 then s = 20 end
    return s
end

hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })
hl.curve("snappy", { type = "bezier", points = { { 0.05, 0.9 }, { 0.1, 1.0 } } })
hl.curve("spring", { type = "bezier", points = { { 0.22, 1.35 }, { 0.36, 1.0 } } })
hl.curve("bouncy", { type = "bezier", points = { { 0.18, 1.50 }, { 0.32, 0.98 } } })
hl.curve("silk", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
hl.curve("instant", { type = "bezier", points = { { 0.0, 1.0 }, { 0.0, 1.0 } } })
-- Material-style emphasized curves: decelerate for things arriving,
-- accelerate for things leaving (exits should feel lighter than entries).
hl.curve("emphasizedDecel", { type = "bezier", points = { { 0.05, 0.7 }, { 0.1, 1.0 } } })
hl.curve("emphasizedAccel", { type = "bezier", points = { { 0.3, 0.0 }, { 0.8, 0.15 } } })

hl.animation({ leaf = "windowsIn", enabled = true, speed = scaledSpeed(4), bezier = animCurve, style = animWinStyle })
hl.animation({ leaf = "windowsOut", enabled = true, speed = scaledSpeed(2), bezier = "emphasizedAccel", style = animWinStyle })
hl.animation({ leaf = "windowsMove", enabled = true, speed = scaledSpeed(4), bezier = animCurve })
hl.animation({ leaf = "fade", enabled = true, speed = scaledSpeed(3), bezier = "emphasizedDecel" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = scaledSpeed(2), bezier = "emphasizedAccel" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = scaledSpeed(4), bezier = "ease" })
hl.animation({ leaf = "border", enabled = true, speed = scaledSpeed(3), bezier = "emphasizedDecel" })
hl.animation({ leaf = "workspaces", enabled = true, speed = scaledSpeed(5), bezier = animCurve, style = animWsStyle })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = scaledSpeed(5), bezier = animCurve, style = animSpecialStyle })
hl.animation({ leaf = "borderangle", enabled = borderSpin, speed = borderSpeed, bezier = "linear", style = "loop" })
hl.animation({ leaf = "layers", enabled = layersAnim, speed = scaledSpeed(3), bezier = animCurve, style = animLayerStyle })
hl.animation({ leaf = "fadeLayers", enabled = layersAnim, speed = scaledSpeed(3), bezier = "ease" })
hl.animation({ leaf = "layersOut", enabled = layersAnim, speed = scaledSpeed(2), bezier = "emphasizedAccel", style = animLayerStyle == "fade" and "fade" or "popin 95%" })
hl.animation({ leaf = "fadeLayersOut", enabled = layersAnim, speed = scaledSpeed(2), bezier = "emphasizedAccel" })

-- ## Touchpad gestures ------------------------------------------------------
if veyraPrefs.gesture_workspace_enabled ~= false then
    hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
end

-- ## Dropdown terminal (SUPER + `) ------------------------------------------
hl.window_rule({
    match = { class = "^(dropterm)$" },
    float = true,
    size = { "monitor_w*0.70", "monitor_h*0.60" },
    move = { "monitor_w*0.15", "monitor_h*0.06" },
    workspace = "special:term",
})
hl.bind("SUPER + grave", function()
    local hasDropterm = false
    for _, win in ipairs(hl.get_windows()) do
        if win.class == "dropterm" then
            hasDropterm = true
            break
        end
    end
    if not hasDropterm then
        hl.exec_cmd([[sh -c 'if command -v kitty >/dev/null 2>&1; then exec kitty -1 --class dropterm; elif command -v foot >/dev/null 2>&1; then exec foot --app-id=dropterm; elif command -v alacritty >/dev/null 2>&1; then exec alacritty --class dropterm; fi']])
    end
    hl.dispatch(hl.dsp.workspace.toggle_special("term"))
end)

-- ## App -> workspace placement ---------------------------------------------
hl.window_rule({ match = { class = "^(discord|vesktop|org\\.telegram\\.desktop|telegram-desktop)$" }, workspace = "3 silent" })
hl.window_rule({ match = { class = "^([Ss]potify)$" }, workspace = "4 silent" })

-- Smart single-window gaps removed: gaps are now uniform (see userprefs.lua)
-- so windows do not jump when a second window opens.

-- ## Hide sensitive windows from screen sharing / OBS / portals
hl.window_rule({
    match = { class = "^(proton-pass|Proton Pass|org\\.keepassxc\\.KeePassXC|bitwarden|Bitwarden|1Password|org\\.telegram\\.desktop|telegram-desktop)$" },
    no_screen_share = true,
})

-- ## Night Light (hyprsunset) ------------------------------------------------
hl.bind("SUPER + ALT + N", hl.dsp.exec_cmd("qs ipc call nightLight toggle"))

-- ## Screen Shader Cycle -----------------------------------------------------
hl.bind("SUPER + ALT + H", hl.dsp.exec_cmd("qs ipc call screenShader cycle"))
