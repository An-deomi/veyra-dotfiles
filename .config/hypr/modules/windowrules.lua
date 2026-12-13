-- Veyra window rules merged with the former Noctalia gaming workspace rules.
-- Existing Veyra-specific rules are preserved; Noctalia-only window classes are omitted.

-- Generic floating position and size persistence from the previous setup.
-- Window rules wiki https://wiki.hypr.land/Configuring/Basics/Window-Rules/

-- Preserve floating window sizes for all applications.
hl.window_rule({
    match = { float = true },
    persistent_size = true,
})

-- Center titled native Wayland floating windows.
-- Leave XWayland popup positioning to the applications.
hl.window_rule({
    match = {
        float = true,
        title = "^(.+)$",
        xwayland = false,
    },
    center = true,
})

-- Picture-in-Picture
hl.window_rule({
    match             = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" },
    float             = true,
    keep_aspect_ratio = true,
    size              = { "max(monitor_w, monitor_h)*0.25", "min(monitor_w, monitor_h)*0.25" },
    pin               = true,
})

-- Prevent idle dimming/locking while any window is fullscreen (movies, games, etc.)
hl.window_rule({
    name = "inhibit-idle-fullscreen",
    match = { class = ".*" },
    idle_inhibit = "fullscreen",
})

-- Gaming
local gamingApps = "^(steam_app.*|gamescope)$"
local gamingWorkspace = "name:gaming"

hl.window_rule({ match = { content = "game" }, workspace = gamingWorkspace, idle_inhibit = "focus" })
hl.window_rule({ match = { xdg_tag = "^(.*game.*)$" }, workspace = gamingWorkspace, fullscreen_state = 2, content = "game", sync_fullscreen = true, immediate = true, idle_inhibit = "focus" })
hl.window_rule({ match = { class = gamingApps }, workspace = gamingWorkspace, idle_inhibit = "focus" })
hl.window_rule({ match = { class = "^(steam)$", title = "^(Friends List)$" }, float = true })
hl.window_rule({ match = { class = "^(steam)$", title = "^(Launching\\.{3})$" }, float = true, center = true, workspace = gamingWorkspace })
hl.window_rule({
    match = {
        class         = gamingApps,
        title         = "^(.+)$",
        initial_title = "negative:^(.*\\\\home\\\\.*)$",
    },
    content          = "game",
    decorate         = false,
    fullscreen_state = 2,
    size             = { "monitor_w", "monitor_h" },
    sync_fullscreen  = true,
    immediate        = true,
})
hl.window_rule({
    match = {
        class         = "^(steam_app.*)$",
        initial_title = "^$",
    },
    center           = true,
    float            = true,
    fullscreen       = false,
    fullscreen_state = 0,
    workspace        = gamingWorkspace,
})
hl.window_rule({
    match = { class = "^(dota2)$" },
    workspace = gamingWorkspace,
    content = "game",
    decorate = false,
    fullscreen_state = 2,
    size = { "monitor_w", "monitor_h" },
    sync_fullscreen = true,
    immediate = true,
    idle_inhibit = "focus",
})


-- Apps
-- Optional output preference; nil leaves Hyprland free to choose the monitor.
local userPrefs = require("local_prefs")
local primaryMonitor = userPrefs.primary_monitor or os.getenv("VEYRA_PRIMARY_MONITOR")
local function addMonitorAwareRule(rule)
    if primaryMonitor and primaryMonitor ~= "" then
        rule.monitor = primaryMonitor
    end
    hl.window_rule(rule)
end
-- Veyra's standalone utility windows should always open centered and floating.
addMonitorAwareRule({
    match = { title = "^Veyra Settings$" },
    float = true,
    center = true,
    -- The app lays its pages out as a single bounded column, so a narrower
    -- window keeps the controls close to their labels instead of leaving
    -- hundreds of pixels of dead space on both sides.
    size = { "monitor_w*0.75", "monitor_h*0.88" },
    opacity = "1.0 override",
    border_size = 1,
})
addMonitorAwareRule({
    match = { title = "^Veyra Keybinds Manager$" },
    float = true,
    center = true,
    size = { "monitor_w*0.72", "monitor_h*0.84" },
    opacity = "1.0 override",
    border_size = 1,
})
addMonitorAwareRule({ match = { class = "^(.*\\.exe)$" }, float = true, center = true, fullscreen_state = 0 })
addMonitorAwareRule({ match = { class = "^(.*[Ll]auncher.*)$" }, float = true })
hl.window_rule({ match = { class = "^(.*[Cc]alc.*)$" }, float = true, size = { "max(monitor_w, monitor_h)*0.17", "min(monitor_w, monitor_h)*0.43" } })
hl.window_rule({ match = { class = "^(org\\.kde\\.keditfiletype)$" }, float = true })
hl.window_rule({ match = { class = "^(org\\.kde\\.ark)$" }, size = { "max(monitor_w, monitor_h)*0.40", "min(monitor_w, monitor_h)*0.40" } })
hl.window_rule({ match = { class = "^(.*satty.*)$", title = "^(Satty)$" }, min_size = { "max(monitor_w, monitor_h)*0.35", "min(monitor_w, monitor_h)*0.35" }, float = true })
hl.window_rule({ match = { class = "^(dev\\.)?(noctalia\\.Noctalia(\\.Settings)?)$" }, float = true, size = { "monitor_w*0.70", "monitor_h*0.70" } })
hl.window_rule({
    match = {
        class = "^(org\\.kde\\.dolphin)$",
        title = "negative:^(Moving.*|Create New.*|Extract.*|Compress.*|Copying.*|Progress.*|Configure.*|Properties.*|Choose\\sApplication.*)$",
    },
    float = true,
    size = { "max(monitor_w, monitor_h)*0.50", "min(monitor_w, monitor_h)*0.55" },
    move = {
        "max(20, min(cursor_x - (window_w*0.50), monitor_w - window_w + 20))", -- X axis clamping
        "max(20, min(cursor_y - 50, monitor_h - window_h + 20))" -- Y axis clamping
    },
})

-- Opacity & Frosted Glass Overrides (configurable via Veyra Settings -> Hyprland -> Per-App Opacity)
local veyraPrefs = require("veyra_prefs")
local function appOpacityRule(prefKey, defaultPct)
    local pct = tonumber(veyraPrefs[prefKey])
    if pct == nil then pct = defaultPct end
    if pct < 50 then pct = 50 end
    if pct > 100 then pct = 100 end
    if pct >= 100 then
        return "1.0 override"
    end
    local active = pct / 100.0
    local inactive = math.max(0.50, active - 0.06)
    return string.format("%.2f %.2f", active, inactive)
end

local terminals = "^(kitty|ghostty|[Kk]onsole|Alacritty|foot|gnome-terminal|xfce[0-9]?-terminal)$"

-- Terminals manage their own background alpha so terminal text stays 100% crisp.
hl.window_rule({ match = { class = terminals }, opacity = "1.0 override" })
hl.window_rule({
    name = "veyra-floating-terminal",
    match = { class = "^(veyra-floating-terminal|kitty-floating)$" },
    float = true,
    center = true,
    size = { "monitor_w*0.58", "monitor_h*0.60" },
    opacity = "1.0 override",
})

-- Per-app opacity rules controlled by Veyra Settings (defaults match Veyra's frosted glass balance).
hl.window_rule({ match = { class = "^(firefox|zen-browser|zen|google-chrome|chromium|brave-browser|vivaldi-stable)$" }, opacity = appOpacityRule("app_opacity_browsers", 100) })
hl.window_rule({ match = { class = "^(discord|vesktop)$" }, opacity = appOpacityRule("app_opacity_discord", 93) })
hl.window_rule({ match = { class = "^([Ss]potify)$" }, opacity = appOpacityRule("app_opacity_spotify", 93) })
hl.window_rule({ match = { class = "^(org\\.telegram\\.desktop|telegram-desktop)$" }, opacity = appOpacityRule("app_opacity_telegram", 93) })
hl.window_rule({ match = { class = "^(org\\.kde\\.dolphin)$" }, opacity = appOpacityRule("app_opacity_dolphin", 93) })
hl.window_rule({ match = { class = "^(codium|VSCodium|code-oss|dev\\.zed\\.Zed)$" }, opacity = appOpacityRule("app_opacity_editors", 95) })
hl.window_rule({ match = { class = "^(mpv|org\\.kde\\.haruna|.*plex.*|org\\.kde\\.gwenview|.*vlc.*)$" }, opacity = appOpacityRule("app_opacity_media", 100) })

-- Float Utility Windows with clean centered proportions
local floatApps = {
    { match = { class = "^(kvantummanager|qt[56]ct|nwg-look)$" }, size = { "monitor_w*0.48", "monitor_h*0.62" } },
    { match = { class = "^(org\\.pulseaudio\\.pavucontrol|pavucontrol|blueman-manager|nm-applet|nm-connection-editor)$" }, size = { "monitor_w*0.44", "monitor_h*0.56" } },
    { match = { title = "^(Winetricks.*|Protontricks.*)$" } },
}
for _, item in ipairs(floatApps) do
    local rule = { match = item.match, float = true, center = true }
    if item.size then
        rule.size = item.size
    end
    hl.window_rule(rule)
end

-- Float Common Modals
local modalMatches = {
    { title = "^(Open|Authentication Required|Add Folder to Workspace|Choose Files|Save As|Confirm to replace files|File Operation Progress)$" },
    { initial_title = "^(Open File)$" },
    { class = "^([Xx]dg-desktop-portal-gtk)$" },
    { title = "^(File Upload|Choose wallpaper|Library)(.*)$" },
    { class = "^(.*dialog.*)$" },
    { title = "^(.*dialog.*)$" },
    { class = "^(hyprland-share-picker)$"},
}
for _, m in ipairs(modalMatches) do hl.window_rule({ match = m, float = true }) end

-- Ignore maximize requests from all apps. You'll probably like this.
hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Fix some dragging issues with XWayland
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

-- Optional rules managed by Veyra Settings. The generated file lives outside
-- the repository and can be removed to return to the built-in rules only.
local home = os.getenv("HOME") or ""
local configHome = os.getenv("XDG_CONFIG_HOME")
if not configHome or configHome == "" then
    configHome = home .. "/.config"
end
local customRulesPath = configHome .. "/hypr/windowrules.local.lua"
local customOk, customErr = pcall(dofile, customRulesPath)
if not customOk and customErr and not tostring(customErr):match("No such file") then
    print("[Veyra] Could not load custom window rules: " .. tostring(customErr))
end
