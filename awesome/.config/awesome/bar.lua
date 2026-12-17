-- bar.lua
local gears     = require("gears")
local awful     = require("awful")
local wibox     = require("wibox")
local beautiful = require("beautiful")
local vars      = require("vars")
local menu      = require("menu")
local widgets   = require("widgets")

local modkey = vars.modkey

local function sep()
    return wibox.widget.separator { orientation = "vertical", forced_width = 2, color = "#FF0000" }
end

-- on-click interactions per workspace (tag in awesomewm)
local taglist_buttons = gears.table.join(
    awful.button({ }, 1, function(t) t:view_only() end),
    awful.button({ modkey }, 1, function(t)
        if client.focus then client.focus:move_to_tag(t) end
    end),
    awful.button({ }, 3, awful.tag.viewtoggle),
    awful.button({ modkey }, 3, function(t)
        if client.focus then client.focus:toggle_tag(t) end
    end),
    awful.button({ }, 4, function(t) awful.tag.viewnext(t.screen) end),
    awful.button({ }, 5, function(t) awful.tag.viewprev(t.screen) end)
)


-- on-click interactions per clickable window in bottom bar 
local tasklist_buttons = gears.table.join(
    awful.button({ }, 1, function(c)
        if c == client.focus then
            c.minimized = true
        else
            c:emit_signal("request::activate", "tasklist", { raise = true })
        end
    end),
    awful.button({ }, 3, function()
        awful.menu.client_list({ theme = { width = 250 } })
    end),
    awful.button({ }, 4, function() awful.client.focus.byidx(1) end),
    awful.button({ }, 5, function() awful.client.focus.byidx(-1) end)
)
local function set_wallpaper(s)
    local wallpaper = beautiful.wallpaper
    if not wallpaper then return end
    if type(wallpaper) == "function" then wallpaper = wallpaper(s) end
    gears.wallpaper.maximized(wallpaper, s, true)
end

-- Re-set wallpaper when a screen's geometry changes (e.g. different resolution)
screen.connect_signal("property::geometry", set_wallpaper)

awful.screen.connect_for_each_screen(function(s)
    -- somewm: mirrored outputs (kanshi, same position) appear as overlapping screens;
    -- only set up the first one, the duplicate stays empty and invisible underneath

    set_wallpaper(s)

    awful.tag({ "  1  ", "  2  ", "  3  ", "  4  ", "  5  ", "  6  " }, s, awful.layout.layouts[1])

    s.mytaglist = awful.widget.taglist {
        screen  = s,
        filter  = awful.widget.taglist.filter.all,
        buttons = taglist_buttons,
        style   = { font = "Hasklug Mono Book, Bold 18" },
    }

    s.mytasklist = awful.widget.tasklist {
        screen  = s,
        filter  = awful.widget.tasklist.filter.currenttags,
        buttons = tasklist_buttons,
    }

    s.mywibox = awful.wibar({ position = "bottom", screen = s, height = 40 })

    s.mywibox:setup {
        layout = wibox.layout.align.horizontal,
        { -- left
            layout = wibox.layout.fixed.horizontal,
            menu.launcher, sep(),
            s.mytaglist, sep(),
        },
        s.mytasklist, -- middle
        { -- right
            layout = wibox.layout.fixed.horizontal,
            sep(), widgets.keyboard,
            sep(), widgets.battery,
            sep(), widgets.cpu,
            sep(), widgets.gpu,
            sep(), widgets.temps,
            sep(), widgets.clock,
        },
    }
end)


-- somewm: kanshi may rotate/resize outputs after startup; redraw once things have settled
gears.timer { timeout = 2, single_shot = true, autostart = true,
              callback = function() for s in screen do set_wallpaper(s) end end }


-- somewm mirroring: overlapping screens; only the first shows its bar and holds windows
local function first_of(s)
    for o in screen do
        if o.index < s.index and o.geometry.x == s.geometry.x and o.geometry.y == s.geometry.y then return o end
    end
end
local function update_bars()
    for s in screen do if s.mywibox then s.mywibox.visible = not first_of(s) end end
end
update_bars()
screen.connect_signal("list", update_bars)
screen.connect_signal("property::geometry", update_bars)
if os.getenv("WAYLAND_DISPLAY") then
    -- somewm places new outputs side by side after kanshi applied the profile; reapply it
    screen.connect_signal("added", function() awful.spawn("kanshictl reload") end)
end

client.connect_signal("manage", function(c)
    local first = first_of(c.screen)
    if first then c:move_to_screen(first) end
end)
