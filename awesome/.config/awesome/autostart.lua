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
--
-- Pick the autorandr profile matching the connected screens (falls back to mirrored)
run("autorandr --change --default mirrored")
-- Screens: PineTab2 panel is natively portrait; elsewhere use the mirrored profile
run([[
  if xrandr | grep -q '^DSI-1 connected'; then
    xrandr --output DSI-1 --rotate right
    for id in $(xinput list --id-only); do
      case $(xinput list --name-only "$id") in
        *[Pp]ad*) ;;
        *[Tt]ouch*) xinput map-to-output "$id" DSI-1 ;;
      esac
    done
  else
    autorandr -l mirrored
  fi
]])



-- daemons: only start if not already running

-- Compositor (for enabling transparency)
run("pgrep -x picom   || picom -b")
-- Free the SUPER key! (Windows in most keyboards) 
run("pgrep -x xcape   || xcape -e 'Super_L=Control_L|Escape'")

run('pgrep -x xbindkeys || PASSWORD_STORE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/pass" xbindkeys -f "${XDG_CONFIG_HOME:-$HOME/.config}/xbindkeys/config"')

