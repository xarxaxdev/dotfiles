-- vars.lua
local awful = require("awful")

local vars = {}


-- This is used later as the default terminal and editor to run.
-- vars.terminal = "xterm"
vars.terminal   = "kitty -1"
vars.editor     = os.getenv("EDITOR") or "vim"
vars.editor_cmd = vars.terminal .. " -e " .. vars.editor
-- Default modkey.
-- Usually, Mod4 is the key with a logo between Control and Alt.
-- If you do not like this or do not have such a key,
-- I suggest you to remap Mod4 to another key using xmodmap or other tools.
-- However, you can use another modifier like Mod1, but it may interact with others.
vars.modkey     = "Mod4"


local all_layouts = {   -- defaults, kept for reference
    awful.layout.suit.floating,
    awful.layout.suit.tile,
    awful.layout.suit.tile.left,
    awful.layout.suit.tile.bottom,
    awful.layout.suit.tile.top,
    awful.layout.suit.fair,
    awful.layout.suit.fair.horizontal,
    awful.layout.suit.spiral,
    awful.layout.suit.spiral.dwindle,
    awful.layout.suit.max,
    awful.layout.suit.max.fullscreen,
    awful.layout.suit.magnifier,
    awful.layout.suit.corner.nw,
}

if awful.layout.append_default_layouts then          -- awesome-git / somewm
    tag.connect_signal("request::default_layouts", function()
        awful.layout.append_default_layouts({ awful.layout.suit.floating })
    end)
else                                                  -- awesome 4.3
    awful.layout.layouts = { awful.layout.suit.floating }
end

-- awful.layout.layouts = all_layouts   -- swap back if needed

return vars
