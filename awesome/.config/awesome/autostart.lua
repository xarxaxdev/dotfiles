local awful = require("awful")

local function run(cmd)
    awful.spawn.with_shell(cmd)
end

awful.spawn.with_shell("pgrep -x voxtype || voxtype daemon")

-- X11 only (awesome); somewm/Wayland skips this: these tools need an X server
if not os.getenv("WAYLAND_DISPLAY") then
    -- Disable screensaver and DPMS
    run("xset s off -dpms s noblank")

    -- Screens: PineTab2 rotation comes from Xorg (xorg.conf.d) and touch from udev; elsewhere use the mirrored profile
    run("xrandr | grep -q '^DSI-1 connected' || autorandr -l mirrored")

    -- Compositor (for enabling transparency)
    run("pgrep -x picom   || picom -b")
    -- Free the SUPER key! (Windows in most keyboards)
    run("pgrep -x xcape   || xcape -e 'Super_L=Control_L|Escape'")
else
    -- Wayland (somewm): screen profiles via kanshi (autorandr counterpart)
    run("pgrep -x kanshi >/dev/null && kanshictl reload || kanshi")
end


