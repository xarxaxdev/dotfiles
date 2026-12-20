-- menu.lua
local awful         = require("awful")
local beautiful     = require("beautiful")
local menubar       = require("menubar")
-- Enable hotkeys help widget for VIM and other apps
-- when client with a matching name is opened:
local hotkeys_popup = require("awful.hotkeys_popup")
require("awful.hotkeys_popup.keys")   -- vim/etc. hotkey help pages
local vars          = require("vars")

local M = {}

M.awesomemenu = {
    { "hotkeys", function() hotkeys_popup.show_help(nil, awful.screen.focused()) end },
    { "manual", vars.terminal .. " -e man awesome" },
    { "edit config", vars.editor_cmd .. " " .. awesome.conffile },
    { "restart", awesome.restart },
    { "quit", function() awesome.quit() end },
}

M.mainmenu = awful.menu({
    items = {
        { "j4-dmenu", function()
        awful.spawn.with_shell("j4-dmenu-desktop --dmenu=bemenu --display-binary --usage-log=${XDG_CACHE_HOME:-$HOME/.cache}/j4-dmenu-desktop-usage.log")
    end },
        { "awesome", M.awesomemenu, beautiful.awesome_icon },
        { "open terminal", vars.terminal },
    },
    theme = { font = beautiful.font, height = 30, width = 250 },
})

M.launcher = awful.widget.launcher({ image = beautiful.awesome_icon, menu = M.mainmenu })

menubar.utils.terminal = vars.terminal

return M
