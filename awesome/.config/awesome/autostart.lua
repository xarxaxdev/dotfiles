local awful = require("awful")

local function run(cmd)
    awful.spawn.with_shell(cmd)
end


-- X11 only (awesome); somewm/Wayland skips this: these tools need an X server
if not os.getenv("WAYLAND_DISPLAY") then
    -- Disable screensaver and DPMS
    run("xset s off -dpms s noblank")

    -- Screens: PineTab2 panel is natively portrait; elsewhere use the mirrored profile
    run([[
      if xrandr | grep -q '^DSI-1 connected'; then
        xrandr --output DSI-1 --rotate right
        xinput map-to-output "pointer:Goodix Capacitive TouchScreen" DSI-1
      else
        autorandr -l mirrored
      fi
    ]])

    -- Compositor (for enabling transparency)
    run("pgrep -x picom   || picom -b")
    -- Free the SUPER key! (Windows in most keyboards)
    run("pgrep -x xcape   || xcape -e 'Super_L=Control_L|Escape'")
else
    -- Wayland (somewm): screen profiles via kanshi (autorandr counterpart)
    run("pgrep -x kanshi || kanshi")
end


