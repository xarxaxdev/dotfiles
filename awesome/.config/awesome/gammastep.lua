-- Warm tint via gammastep (randr on X11, wlr-gamma-control on wlroots Wayland)
local awful   = require("awful")
local naughty = require("naughty")

local M = { on = false, temp = 2700 }
local notif

function M.toggle()
    M.on = not M.on
    if M.on then
        -- X11: sets gamma and exits; Wayland: keeps running to hold the gamma
        awful.spawn.with_shell("pkill -x gammastep; gammastep -P -O " .. M.temp)
    else
        awful.spawn.with_shell("pkill -x gammastep; gammastep -x")
    end
    notif = naughty.notify {
        title       = "Night light",
        text        = M.on and (M.temp .. "K") or "off",
        timeout     = 5,
        position    = "top_right",
        margin      = 1,
        height      = 50,
        fg          = "#ffffff",
        bg          = "#333333",
        replaces_id = notif and notif.id or nil,
    }
end

return M
