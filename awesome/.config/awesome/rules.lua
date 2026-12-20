-- rules.lua
local gears       = require("gears")
local awful       = require("awful")
local beautiful   = require("beautiful")
local vars        = require("vars")
local keybindings = require("keybindings")

local modkey = vars.modkey

local clientbuttons = gears.table.join(
    awful.button({ }, 1, function(c)
        awful.spawn("pkill -x bemenu")   -- Wayland: click outside closes an open menu (somewm doesn't keep its focus)
        c:emit_signal("request::activate", "mouse_click", { raise = true })
    end),
    awful.button({ modkey }, 1, function(c)
        c:emit_signal("request::activate", "mouse_click", { raise = true })
        awful.mouse.client.move(c)
    end),
    awful.button({ modkey }, 3, function(c)
        c:emit_signal("request::activate", "mouse_click", { raise = true })
        awful.mouse.client.resize(c)
    end)
)

awful.rules.rules = {
    -- all clients
    { rule = { },
      properties = { border_width = beautiful.border_width,
                     border_color = beautiful.border_normal,
                     focus        = awful.client.focus.filter,
                     raise        = true,
                     keys         = keybindings.clientkeys,
                     buttons      = clientbuttons,
                     screen       = awful.screen.preferred,
                     placement    = awful.placement.no_overlap + awful.placement.no_offscreen } },

    -- titlebars on normal windows and dialogs
    { rule_any = { type = { "normal", "dialog" } },
      properties = { titlebars_enabled = true } },
    -- somewm: mirrored outputs (kanshi, same position) appear as two overlapping screens.
    -- Keep windows on the primary screen (the one with the bar) while that is the case.
    { rule = {}, properties = { screen = function(c)
        local p = screen.primary
        for s in screen do
            if s ~= p and s.geometry.x == p.geometry.x and s.geometry.y == p.geometry.y then return p end
        end
        return c.screen
    end } },
-- kitty: let the WM maximize it (somewm ignores the client's own maximize request,
-- and kitty would otherwise size itself from the unrotated output mode)
{ rule = { class = "kitty" }, properties = { maximized = true } },

    -- Floating clients.
    -- { rule_any = {
    --     instance = {
    --       "DTA",  -- Firefox addon DownThemAll.
    --       "copyq",  -- Includes session name in class.
    --       "pinentry",
    --     },
    --     class = {
    --       "Arandr",
    --       "Blueman-manager",
    --       "Gpick",
    --       "Kruler",
    --       "MessageWin",  -- kalarm.
    --       "Sxiv",
    --       "Tor Browser", -- Needs a fixed window size to avoid fingerprinting by screen size.
    --       "Wpa_gui",
    --       "veromix",
    --       "xtightvncviewer"},

    --     -- Note that the name property shown in xprop might be set slightly after creation of the client
    --     -- and the name shown there might not match defined rules here.
    --     name = {
    --       "Event Tester",  -- xev.
    --     },
    --     role = {
    --       "AlarmWindow",  -- Thunderbird's calendar.
    --       "ConfigManager",  -- Thunderbird's about:config.
    --       "pop-up",       -- e.g. Google Chrome's (detached) Developer Tools.
    --     }
    --   }, properties = { floating = true }},

    -- Add titlebars to normal clients and dialogs
    -- { rule_any = {type = { "normal", "dialog" }
    --   }, properties = { titlebars_enabled = true }
    -- },

    -- Set Firefox to always map on the tag named "2" on screen 1.
    -- { rule = { class = "Firefox" },
    --   properties = { screen = 1, tag = "2" } },
     


}
