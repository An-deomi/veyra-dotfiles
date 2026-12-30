-- Workspace placement is intentionally monitor-agnostic by default.
-- Set VEYRA_PRIMARY_MONITOR in your session environment to pin these workspaces
-- to a named output (for example: DP-1). Leave it unset for automatic placement.
local userPrefs = require("local_prefs")
local veyraPrefs = require("veyra_prefs")
local primaryMonitor = veyraPrefs.primary_monitor
if not primaryMonitor or primaryMonitor == "" then
    primaryMonitor = userPrefs.primary_monitor or os.getenv("VEYRA_PRIMARY_MONITOR")
end
local persistentCount = tonumber(veyraPrefs.persistent_workspaces)
if persistentCount == nil then
    persistentCount = 3
end
persistentCount = math.max(0, math.min(9, math.floor(persistentCount)))

local gamingRule = {
    workspace = "name:gaming",
    default = true,
}
if primaryMonitor and primaryMonitor ~= "" then
    gamingRule.monitor = primaryMonitor
end
hl.workspace_rule(gamingRule)

for workspace = 1, persistentCount do
    local rule = {
        workspace = tostring(workspace),
        default = true,
        persistent = true,
    }
    if primaryMonitor and primaryMonitor ~= "" then
        rule.monitor = primaryMonitor
    end
    hl.workspace_rule(rule)
end

-- Smart Gaps & Borderless Single Window (controlled via Veyra Settings -> Hyprland)
local smartGaps = veyraPrefs.smart_gaps == true
local smartBorderless = veyraPrefs.smart_borderless == true
if smartGaps or smartBorderless then
    for _, selector in ipairs({ "w[tv1]", "f[1]" }) do
        local singleRule = { workspace = selector }
        if smartGaps then
            singleRule.gaps_in = 0
            singleRule.gaps_out = 0
        end
        if smartBorderless then
            singleRule.no_border = true
            singleRule.no_rounding = true
        end
        hl.workspace_rule(singleRule)
    end
end
