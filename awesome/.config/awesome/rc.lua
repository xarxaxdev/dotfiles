-- If LuaRocks is installed, make sure that packages installed through it are
-- found (e.g. lgi). If LuaRocks is not installed, do nothing.
pcall(require, "luarocks.loader")


-- Standard awesome library
local gears = require("gears")
require("awful.autofocus")

-- Run garbage collector regularly to prevent memory leaks
gears.timer {
       timeout = 30,
       autostart = true,
       callback = function() collectgarbage() end
}

require("errors")  -- import local errors.lua
require("autostart") -- import local autostart.lua
require("kblayout") -- import local autostart.lua

local vars = require("vars")
-- temporary: the rest of rc.lua (and keybindings.lua) still use these globals
terminal, editor, editor_cmd, modkey = vars.terminal, vars.editor, vars.editor_cmd, vars.modkey


require("theme") -- import local theme.lua
require("bar") -- import local bar.lua
-- loads menu and widgets as well

local keybindings = require("keybindings") -- import local keybindings.lua
root.keys(keybindings.globalkeys)

require("rules") -- import local rules.lua
require("signals") -- import local signals.lua
