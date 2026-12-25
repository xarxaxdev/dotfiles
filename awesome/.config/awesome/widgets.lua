-- widgets.lua
local awful = require("awful")
local wibox = require("wibox")

local function pad(w) return wibox.container.margin(w, 6, 6, 0, 0) end

local W = {}

W.keyboard = pad(awful.widget.keyboardlayout())


W.battery = pad(awful.widget.watch(
    [[bash -c 'b=$(grep -lx Battery /sys/class/power_supply/*/type | head -1); echo "🔋$(cat ${b%/type}/capacity)%"']], 30))

W.cpu = pad(awful.widget.watch(
    [[bash -c "vmstat 1 2 | awk 'END {printf \"💻%d%%\", 100-$15}'; sensors | awk '/^temp1/ && n<3 {printf \"%s%d°\", (n++ ? \" \" : \" 🌡️\"), $2}'; free -m | awk 'NR==2 {printf \" 💾%.1f/%.0fG\", $3/1024, $2/1024}'"]], 2))

W.gpu = pad(awful.widget.watch(
    [[bash -c "nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total --format=csv,noheader,nounits | awk -F', ' '{printf \"🎮%d%% 🌡️%d°C 💾%.1f/%.0fG\", $1, $2, $3/1024, $4/1024}'"]], 2))



local clock = wibox.widget.textclock("%a %d.%m.%Y %H:%M")
awful.widget.calendar_popup.month():attach(clock, "br")
W.clock = pad(clock)

return W
