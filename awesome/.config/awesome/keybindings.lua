-- Standard awesome library
local gears = require("gears")
local awful = require("awful")
local menubar = require("menubar")
local hotkeys_popup = require("awful.hotkeys_popup")

local vars   = require("vars")
local modkey = vars.modkey
-- local modkey = "Mod4" -- Super/Windows key
-- numpad key codes 1-9
local numpad_map = { 87, 88, 89, 83, 84, 85, 79, 80, 81 } 

-- Custom logics
-- redshift replacement; working for x11 AND wayland
local gammastep = require("gammastep")
-- logic for moving around focused window
local snap_edge = require("snap_edge")

local naughty = require("naughty")

-- Backlight via brightnessctl (sysfs) + external monitors via ddcutil (DDC/CI)
-- Both work the same on X11/Wayland
local bl_notif
local function backlight(arg)
    awful.spawn.easy_async("brightnessctl -m set " .. arg, function(out)
        local pct = out:match("(%d+)%%")
        if not pct then return end   -- no backlight on this machine
        -- mirror onto external monitors; slow, so fire and forget
        awful.spawn.with_shell("command -v ddcutil >/dev/null && ddcutil --noverify setvcp 10 " .. pct .. " >/dev/null 2>&1")
        bl_notif = naughty.notify {
            title       = "Backlight",
            text        = "Brightness: " .. pct .. "%",
            timeout     = 5,
            position    = "top_right",
            margin      = 1,
            height      = 50,
            fg          = "#ffffff",
            bg          = "#333333",
            replaces_id = bl_notif and bl_notif.id or nil,
        }
    end)
end

local function launcher()
    awful.spawn.with_shell("j4-dmenu-desktop --dmenu=bemenu --display-binary --usage-log=${XDG_CACHE_HOME:-$HOME/.cache}/j4-dmenu-desktop-usage.log")
end


-- Ctrl+Up/Down -> PageUp/PageDown, without xdotool (awesome's own fake_input)
local function remap(key)
    return function()
        root.fake_input("key_release", "Control_L")   -- let go of Ctrl so the app sees a plain PageUp/Down
        root.fake_input("key_press", key)
        root.fake_input("key_release", key)
        root.fake_input("key_press", "Control_L")     -- Ctrl is still physically held
    end
end




-- {{{ Key bindings
local globalkeys = gears.table.join(
    -- Voice dictation
    awful.key({ "Control", "Mod1" }, "d", function() awful.spawn("voxtype record toggle") end,
              { description = "dictate", group = "launcher" }),
    -- opencode screenshot sending
    awful.key({ "Control" }, "Print", function() awful.spawn(os.getenv("HOME") .. "/.local/bin/aio_sandbox.sh shot") end,
              { description = "screenshot for OpenCode", group = "launcher" }),
    -- Cross-desktop launchers (mirrored in xbindkeys for other X11 desktops, and in KDE via setup.sh: setup_kde_shortcuts)
    awful.key({ "Control", "Mod1" }, "t",      function() awful.spawn("kitty --start-as=maximized") end,
              {description = "terminal", group = "launcher"}),
    awful.key({ "Control", "Mod1" }, "p",      function() awful.spawn("passagemenu-otp -i") end,
              {description = "passwords / OTP", group = "launcher"}),
    awful.key({ "Control", "Mod1" }, "n",      function() awful.spawn("networkmanager_dmenu -i") end,
              {description = "network menu", group = "launcher"}),
    awful.key({ "Control", "Mod1" }, "Return", function() awful.spawn("warpd --hint2 --click 1") end,
              {description = "keyboard mouse (warpd)", group = "launcher"}),
    awful.key({ "Control", "Mod1" }, "j",      function() awful.spawn("dmenu-emoji") end,
              {description = "emoji picker", group = "launcher"}),
    awful.key({ "Control", "Mod1" }, "f",      function() awful.spawn("omnifind") end,
              {description = "open any file", group = "launcher"}),
    -- Page_Up/Page_Down
    awful.key({ "Control" }, "Down", remap("Next")),    -- Next  = Page_Down
    awful.key({ "Control" }, "Up",   remap("Prior")),   -- Prior = Page_Up
    -- Brightness control
    awful.key({"Control","Mod1"}, "l", function() gammastep.toggle() end),
    awful.key({}, "XF86MonBrightnessUp",   function() backlight("+10%") end),
    awful.key({}, "XF86MonBrightnessDown", function() backlight("10%-") end),
    -- Volume down
    awful.key({}, "XF86AudioLowerVolume",
        function()
            awful.spawn.easy_async_with_shell(
                "pactl set-sink-volume @DEFAULT_SINK@ -5% && pactl get-sink-volume @DEFAULT_SINK@ |tr '/' '\n' | sed -n '2p' | tr -cd '0-9%' ",
                function(out)
                    naughty.notify{
                        text = "📢 " .. out,
                        timeout = 2
                    }
                end
            )
        end),
    -- Volume up
    awful.key({}, "XF86AudioRaiseVolume",
        function()
            awful.spawn.easy_async_with_shell(
                "pactl set-sink-volume @DEFAULT_SINK@ +5% && pactl get-sink-volume @DEFAULT_SINK@ |tr '/' '\n' | sed -n '2p' | tr -cd '0-9%' ",
                function(out)
                    naughty.notify{
                        text = "📢 " .. out,
                        timeout = 2
                    }
                end
            )
        end),
    -- Mute toggle
    awful.key({}, "XF86AudioMute",
        function()
            awful.spawn.with_shell("pactl set-sink-mute @DEFAULT_SINK@ toggle")
    end),
    -- Show shortcuts
    awful.key({ "Mod4",}, "h",hotkeys_popup.show_help),
    -- Standard program
    awful.key({ "Mod4", }, "r", awesome.restart), -- yeload config
    awful.key({"Control","Mod1"}, "r", awesome.restart),
    -- QUIT (default config is Modkey + Shift + q)
    awful.key({ "Mod1", "Control" }, "q",  function() awesome.quit() end ),
    -- Screencap region
    awful.key({}, "Print", function() awful.spawn("screencap") end),
    -- Screencap region with a qr to get the totp link
    awful.key({ "Shift" }, "Print", function() awful.spawn("qr") end,
              {description = "read QR code", group = "launcher"}),
    -- Launcher on Super alone (look at autostart/xcape to see why this key combo)
    awful.key({ "Control" }, "Escape", function()
        awful.spawn.with_shell(
            "j4-dmenu-desktop --dmenu=bemenu --display-binary --usage-log=${XDG_CACHE_HOME:-$HOME/.cache}/j4-dmenu-desktop-usage.log")
    end),
    -- Changing workspace (tag in  awesomewm)
    awful.key({ "Control","Mod1" }, "Left",  function()
        local t = awful.screen.focused().selected_tag
        if t and t.index > 1 then
            awful.tag.viewprev()
        end
    end),
    awful.key({ "Control","Mod1" }, "Right",  function()
        local t = awful.screen.focused().selected_tag
        if t and t.index < #t.screen.tags then
            awful.tag.viewnext()
        end
    end),
    -- El clasico ALT + TAB
    awful.key({ "Mod1",           }, "Tab",
        function ()
            -- awful.client.focus.history.previous()
            awful.client.focus.byidx(-1)
            if client.focus then
                client.focus:raise()
            end
        end,
        {description = "go back", group = "client"}),

    awful.key({ modkey, "Control" }, "n",
              function ()
                  local c = awful.client.restore()
                  -- Focus restored client
                  if c then
                    c:emit_signal(
                        "request::activate", "key.unminimize", {raise = true}
                    )
                  end
              end,
              {description = "restore minimized", group = "client"}),
       -- Menubar
    awful.key({ modkey }, "p", function() menubar.show() end,
              {description = "show the menubar", group = "launcher"})
)



-- Client keys
local clientkeys = gears.table.join(    
    -- maximize
    awful.key({ "Mod4" }, "Shift_R",function(c)
        c.maximized = not c.maximized
        c:raise()
    end),
    -- Good ol' relliable
    awful.key({ "Mod1" }, "F4", function(c) c:kill() end),
    -- Move focused client to next tag
    awful.key({ "Control", "Shift", "Mod1" }, "Right",
       function(c)
            if not c then return end
            local s = c.screen
            local tags = s.tags
            local current = s.selected_tag
            if not current then return end
            local idx = gears.table.hasitem(tags, current)
            if not idx then return end
            if idx < #tags then
                local target = tags[idx % #tags + 1]
                c:move_to_tag(target)
                target:view_only() -- optional
            end
        end),
    -- Move focused client to previous tag
    awful.key({ "Control", "Shift", "Mod1" }, "Left",
        function(c)
            if not c then return end
            local s = c.screen
            local tags = s.tags
            local current = s.selected_tag
            if not current then return end
            local idx = gears.table.hasitem(tags, current)
            if not idx then return end

            if idx > 1 then
                local target = tags[(idx - 2) % #tags + 1]
                c:move_to_tag(target)
                target:view_only() -- remove if you don't want to switch
            end
        end,
        {description = "move window to previous workspace", group = "client"}
    ),
    -- Snap to edge/corner - Use numpad
    awful.key({ modkey,  }, "#" .. numpad_map[1], function (c) snap_edge(c, 'bottomleft') end),
    awful.key({ modkey,  }, "#" .. numpad_map[2], function (c) snap_edge(c, 'bottom') end),
    awful.key({ modkey,  }, "#" .. numpad_map[3], function (c) snap_edge(c, 'bottomright') end),
    awful.key({ modkey,  }, "#" .. numpad_map[4], function (c) snap_edge(c, 'left') end),
    awful.key({ modkey,  }, "#" .. numpad_map[5], function (c) snap_edge(c, 'center') end),
    awful.key({ modkey,  }, "#" .. numpad_map[6], function (c) snap_edge(c, 'right') end),
    awful.key({ modkey,  }, "#" .. numpad_map[7], function (c) snap_edge(c, 'topleft') end),
    awful.key({ modkey,  }, "#" .. numpad_map[8], function (c) snap_edge(c, 'top') end),
    awful.key({ modkey,  }, "#" .. numpad_map[9], function (c) snap_edge(c, 'topright') end),
    -- Snap to edge/corner - Use arrow keys
    awful.key({ modkey,  }, "Down",  function (c) snap_edge_4d(c, 'bottom') end),
    awful.key({ modkey,  }, "Left",  function (c) snap_edge_4d(c, 'left') end),
    awful.key({ modkey,  }, "Right", function (c) snap_edge_4d(c, 'right') end),
    awful.key({ modkey,  }, "Up",    function (c) snap_edge_4d(c, 'top') end),
    awful.key({ modkey,           }, "F11",
        function (c)
            c.fullscreen = not c.fullscreen
            c:raise()
        end,
        {description = "toggle fullscreen", group = "client"}),
    awful.key({ modkey, "Shift"   }, "c",      function (c) c:kill()                         end,
              {description = "close", group = "client"}),
    awful.key({ modkey, "Control" }, "space",  awful.client.floating.toggle                     ,
              {description = "toggle floating", group = "client"}),
    awful.key({ modkey, "Control" }, "Return", function (c) c:swap(awful.client.getmaster()) end,
              {description = "move to master", group = "client"}),
    awful.key({ modkey,           }, "o",      function (c) c:move_to_screen()               end,
              {description = "move to screen", group = "client"}),
    awful.key({ modkey,           }, "t",      function (c) c.ontop = not c.ontop            end,
              {description = "toggle keep on top", group = "client"}),
    awful.key({ modkey,           }, "n",
        function (c)
            -- The client currently has the input focus, so it cannot be
            -- minimized, since minimized clients can't have the focus.
            c.minimized = true
        end ,
        {description = "minimize", group = "client"}),
    awful.key({ modkey,           }, "m",
        function (c)
            c.maximized = not c.maximized
            c:raise()
        end ,
        {description = "(un)maximize", group = "client"}),
    awful.key({ modkey, "Control" }, "m",
        function (c)
            c.maximized_vertical = not c.maximized_vertical
            c:raise()
        end ,
        {description = "(un)maximize vertically", group = "client"}),
    awful.key({ modkey, "Shift"   }, "m",
        function (c)
            c.maximized_horizontal = not c.maximized_horizontal
            c:raise()
        end ,
        {description = "(un)maximize horizontally", group = "client"})
)


-- Super alone -> launcher. On X11 xcape does this (Super_L -> Ctrl+Escape); on Wayland there is no xcape,
-- so catch the release of Super_L here, unless another bound key was pressed while Super was held.
if os.getenv("WAYLAND_DISPLAY") then
    local super_used = false
    globalkeys = gears.table.join(globalkeys,
        awful.key({}, "Super_L", function() super_used = false end),                       -- press
        awful.key({ "Mod4" }, "Super_L", nil, function() if not super_used then launcher() end end)) -- release
    for _, keys in ipairs({ globalkeys, clientkeys }) do
        for _, k in ipairs(keys) do
            if k.key ~= "Super_L" then k:connect_signal("press", function() super_used = true end) end
        end
    end
end

return { globalkeys = globalkeys, clientkeys = clientkeys }
