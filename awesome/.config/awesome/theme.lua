-- theme.lua
local gears     = require("gears")
local beautiful = require("beautiful")

beautiful.init(gears.filesystem.get_themes_dir() .. "default/theme.lua")

beautiful.wallpaper = os.getenv("HOME") .. "/Pictures/desktop_bg/desktop.jpg"
beautiful.font          = "Hasklug Mono Book, Bold 12"
beautiful.border_width  = 6
beautiful.border_focus  = "#ff0000"
beautiful.border_normal = "#777777"

beautiful.taglist_bg_occupied = "#444444"
beautiful.taglist_fg_occupied = "#ffffff"
beautiful.taglist_fg_empty    = "#777777"


beautiful.notification_font      = "Hasklug Mono Book, Bold 12"
beautiful.notification_icon_size = 24
beautiful.notification_width     = 300
-- beautiful.notification_height    = 220
beautiful.notification_height    = 40
beautiful.notification_margin    = 8


local theme_assets = require("beautiful.theme_assets")
beautiful.awesome_icon = theme_assets.awesome_icon(40, beautiful.bg_focus, beautiful.fg_focus)
