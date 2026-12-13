-- Writes the active XKB layout ("US", "DE", "ES(CAT)") to $XDG_RUNTIME_DIR/kblayout,
-- which vim and the bash prompt read. XKB does the switching (grp:alt_space_toggle);
-- awesome only reports it. Same signals exist in somewm, so this also works on Wayland.
local kbl = require("awful.widget.keyboardlayout")

local dir = os.getenv("XDG_RUNTIME_DIR")
if not dir or dir == "" then return end             -- no runtime dir: nothing to write
local file = dir .. "/kblayout"

local function save()
    local groups = kbl.get_groups_from_group_names(awesome.xkb_get_group_names())
    if not groups then return end                            -- no keymap info (yet)
    local idx = awesome.xkb_get_layout_group() + 1          -- xkb groups are 0-based
    for _, g in ipairs(kbl.get_groups_from_group_names(awesome.xkb_get_group_names())) do
        if g.group_idx == idx then
            local f = io.open(file, "w")
            if f then
                f:write((g.file .. (g.section and ("(" .. g.section .. ")") or "")):upper())
                f:close()
            end
            return
        end
    end
end

awesome.connect_signal("xkb::group_changed", save)
awesome.connect_signal("xkb::map_changed", save)
save()
