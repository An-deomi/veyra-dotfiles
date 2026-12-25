-- Hyprland 0.57 decoration effects not owned by userprefs.lua.
hl.config({
    decoration = {
        wobble = { enabled = false },
    },
})

-- Backdrop blur for transient Veyra popup surfaces only.
-- Fullscreen always-open layers (veyra-shell-overlay, veyra-desktop-widgets)
-- are intentionally excluded to prevent continuous full-screen Kawase blur overhead.
hl.layer_rule({
    name = "veyra-island-popup-blur",
    match = { namespace = "^veyra-island-popup$" },
    blur = true,
    blur_popups = true,
    ignore_alpha = 0.12,
})

-- Frosted backdrop blur for the fullscreen Polkit authentication overlay.
hl.layer_rule({
    name = "veyra-polkit-blur",
    match = { namespace = "^veyra-polkit$" },
    blur = true,
    ignore_alpha = 0.05,
})

-- Crisp instant snap for the 0.45s Boss Arena pixel HUD banner.
hl.layer_rule({
    name = "veyra-boss-arena-noanim",
    match = { namespace = "^veyra-boss-arena$" },
    no_anim = true,
})
