local userPrefs = require("local_prefs")
local veyraPrefs = require("veyra_prefs")

local home = os.getenv("HOME") or ""
local dataHome = os.getenv("XDG_DATA_HOME")
if not dataHome or dataHome == "" then
    dataHome = home .. "/.local/share"
end

local function cursorThemeInstalled(name)
    if not name or name == "" then
        return false
    end
    local candidates = {
        home .. "/.icons/" .. name .. "/cursors",
        home .. "/.icons/" .. name .. "/index.theme",
        dataHome .. "/icons/" .. name .. "/cursors",
        dataHome .. "/icons/" .. name .. "/index.theme",
        "/usr/share/icons/" .. name .. "/cursors",
        "/usr/share/icons/" .. name .. "/index.theme",
    }
    for _, path in ipairs(candidates) do
        local f = io.open(path, "r")
        if f then
            f:close()
            return true
        end
    end
    return false
end

local preferredCursor = veyraPrefs.cursor_theme or userPrefs.cursor_theme or os.getenv("VEYRA_CURSOR_THEME")
local cursorTheme = preferredCursor
if not cursorTheme or cursorTheme == "" or not cursorThemeInstalled(cursorTheme) then
    if cursorThemeInstalled("Bibata-Modern-Ice") then
        cursorTheme = "Bibata-Modern-Ice"
    elseif cursorThemeInstalled("Bibata-Modern-Classic") then
        cursorTheme = "Bibata-Modern-Classic"
    else
        cursorTheme = "Adwaita"
    end
end

local cursorSize = tonumber(veyraPrefs.cursor_size or userPrefs.cursor_size or os.getenv("VEYRA_CURSOR_SIZE")) or 24

hl.env("XCURSOR_SIZE", tostring(cursorSize))
hl.env("HYPRCURSOR_SIZE", tostring(cursorSize))
hl.env("XCURSOR_THEME", cursorTheme)
hl.env("HYPRCURSOR_THEME", cursorTheme)

-- Use KDEPlasmaPlatformTheme6 for Qt6 apps (Dolphin, etc.) so /kdeglobals ConfigChanged
-- and /KGlobalSettings notifyChange recolor open windows live without restart.
hl.env("QT_QPA_PLATFORMTHEME", "kde")
hl.env("QT_QPA_PLATFORMTHEME_QT5", "qt5ct")
hl.env("QT_QPA_PLATFORMTHEME_QT6", "kde")
-- Wayland GTK 3 ignores gtk-modules in settings.ini unless GTK_MODULES is set;
-- colorreload-gtk-module watches ~/.config/gtk-3.0/colors.css for live reloads.
hl.env("GTK_MODULES", "colorreload-gtk-module")
-- Load Veyra's GIO module in GTK 4 / Libadwaita apps to watch and live-reload gtk-4.0/veyra.css.
hl.env("GIO_EXTRA_MODULES", home .. "/.local/lib/veyra-gio-modules")

-- Pin Hyprland to Intel iGPU (all display outputs are wired to 0000:00:02.0)
-- so the NVIDIA MX130 dGPU can stay asleep until explicitly offloaded.
local igpuHandle = io.popen("readlink -f /dev/dri/by-path/pci-0000:00:02.0-card 2>/dev/null")
if igpuHandle then
    local igpuCard = igpuHandle:read("*l")
    igpuHandle:close()
    if igpuCard and igpuCard:match("^/dev/dri/card%d+$") then
        hl.env("AQ_DRM_DEVICES", igpuCard)
        local ihd = io.open("/usr/lib/dri/iHD_drv_video.so", "r") or io.open("/usr/lib64/dri/iHD_drv_video.so", "r")
        if ihd then
            ihd:close()
            hl.env("LIBVA_DRIVER_NAME", "iHD")
        end
    end
end
