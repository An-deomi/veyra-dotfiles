-- Lightweight native Alt-Tab window switching (0 MB RAM, no background daemon).
-- SUPER + Tab opens Veyra's visual Island Overview; Alt+Tab gives instant
-- zero-latency switching directly inside Hyprland:
--   ALT + Tab         -> toggle between current and previously focused window
--   ALT + SHIFT + Tab -> cycle through windows on the current workspace

hl.bind("ALT + Tab", hl.dsp.focus({ last = true }))

hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.bring_to_top())
end)
