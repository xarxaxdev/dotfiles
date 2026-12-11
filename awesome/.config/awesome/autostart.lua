local awful = require("awful")

local function run(cmd)
    awful.spawn.with_shell(cmd)
end


-- one-shot settings (safe to re-run)

-- Setup my keyboard layouts
-- CapsLock -> Escape
run("setxkbmap -layout us,de,es -variant ,,cat -option '' -option caps:escape") -- '' stops options piling up
-- Disable screensaver and DPMS
run("xset s off -dpms s noblank")
-- Set up dual screens
run("autorandr -l mirrored")
-- run("autorandr -l mirrored_bkp")


-- daemons: only start if not already running

-- Compositor (for enabling transparency)
run("pgrep -x picom   || picom -b")
-- Free the SUPER key! (Windows in most keyboards) 
run("pgrep -x xcape   || xcape -e 'Super_L=Control_L|Escape'")

run('pgrep -x xbindkeys || PASSWORD_STORE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/pass" xbindkeys -f "${XDG_CONFIG_HOME:-$HOME/.config}/xbindkeys/config"')

run([[
  xrandr | grep -q '^DSI-1 connected' || exit 0
  xrandr --output DSI-1 --rotate right
  for id in $(xinput list --id-only); do
    xinput list --name-only "$id" | grep -qi touch && xinput map-to-output "$id" DSI-1
  done
]])



