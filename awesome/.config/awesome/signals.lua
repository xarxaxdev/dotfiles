-- signals.lua
local gears       = require("gears")
local awful       = require("awful")
local wibox       = require("wibox")
local beautiful   = require("beautiful")
local keybindings = require("keybindings")


-- Keep floating windows inside the workarea: apps restore old sizes (e.g. from 1920x1200),
-- and kanshi changes the screen size when a monitor is (un)plugged.
local function fit(c)
    if not c.screen or c.fullscreen then return end
    local wa, g, bw = c.screen.workarea, c:geometry(), 2 * c.border_width
    if g.width > wa.width - bw or g.height > wa.height - bw then
        c:geometry { width = math.min(g.width, wa.width - bw), height = math.min(g.height, wa.height - bw) }
    end
    awful.placement.no_offscreen(c, { honor_workarea = true })
end

screen.connect_signal("property::workarea", function(s)
    for _, c in ipairs(s.clients) do fit(c) end
end)



-- {{{ Signals
-- Signal function to execute when a new client appears.
client.connect_signal("manage", function(c)
    -- Set the windows at the slave,
    -- i.e. put it at the end of others instead of setting it master.
    -- if not awesome.startup then awful.client.setslave(c) end

    if awesome.startup
      and not c.size_hints.user_position
      and not c.size_hints.program_position then
        awful.placement.no_offscreen(c)
    end
    fit(c)
end)

-- Add a titlebar if titlebars_enabled is set to true in the rules.
client.connect_signal("request::titlebars", function(c)
    local buttons = gears.table.join(
        awful.button({ }, 1, function()
            c:emit_signal("request::activate", "titlebar", { raise = true })
            awful.mouse.client.move(c)
        end),
        awful.button({ }, 3, function()
            c:emit_signal("request::activate", "titlebar", { raise = true })
            awful.mouse.client.resize(c)
        end)
    )

    awful.titlebar(c):setup {
        -- Left
        { awful.titlebar.widget.iconwidget(c),
          buttons = buttons, layout = wibox.layout.fixed.horizontal },
        -- Middle
        { { align = "center", widget = awful.titlebar.widget.titlewidget(c) },
          buttons = buttons, layout = wibox.layout.flex.horizontal },
        -- Right
        { awful.titlebar.widget.maximizedbutton(c),
          awful.titlebar.widget.closebutton(c),
          layout = wibox.layout.fixed.horizontal },
        layout = wibox.layout.align.horizontal,
    }
end)



-- Enable sloppy focus, so that focus follows mouse.
--client.connect_signal("mouse::enter", function(c)
--    c:emit_signal("request::activate", "mouse_enter", {raise = false})
--end)

client.connect_signal("focus",   function(c) c.border_color = beautiful.border_focus  end)
client.connect_signal("unfocus", function(c) c.border_color = beautiful.border_normal end)



-- mirrored (overlapping) screens: keep the same tag selected on both
tag.connect_signal("property::selected", function(t)
    if not t.selected then return end
    for o in screen do
        if o ~= t.screen and o.geometry.x == t.screen.geometry.x and o.geometry.y == t.screen.geometry.y then
            local ot = o.tags[t.index]
            if ot and not ot.selected then ot:view_only() end
        end
    end
end)
