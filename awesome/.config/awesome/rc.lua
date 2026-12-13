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

-- Keyboard layouts on somewm (Wayland): set in Lua via awful.input.
-- awesome (X11) has no awful.input and gets the same layouts from localectl/Xorg.
local has_input, input = pcall(require, "awful.input")
if has_input then
    input.xkb_layout  = "us,de,es"
    input.xkb_variant = ",,cat"
    input.xkb_options = "grp:alt_space_toggle,caps:escape"
end

require("kblayout") -- import local kblayout.lua

local vars = require("vars")
-- temporary: the rest of rc.lua (and keybindings.lua) still use these globals
terminal, editor, editor_cmd, modkey = vars.terminal, vars.editor, vars.editor_cmd, vars.modkey



-- somewm: rotate the PineTab2 panel here, before the wallpaper/bar are created
-- (kanshi would do it later, after somewm already sized things for portrait)
if output and output.get_by_name then
    local dsi = output.get_by_name("DSI-1")
    if dsi then dsi.transform = "270" end
end

require("theme") -- import local theme.lua
require("bar") -- import local bar.lua
-- loads menu and widgets as well

local keybindings = require("keybindings") -- import local keybindings.lua
root.keys(keybindings.globalkeys)

require("rules") -- import local rules.lua
require("signals") -- import local signals.lua
