-- I hate randomly pasting what was in my clipboard
-- client.connect_signal("button::press", function(c, lx, ly, button)
--     if button == 2 then  -- middle-click
--         -- do nothing
--         return true
--     end
-- end)



-- awful.spawn.with_shell(
--     'if (xrdb -query | grep -q "^awesome\\.started:\\s*true$"); then exit; fi;' ..
--     'xrdb -merge <<< "awesome.started:true";' ..
--     'dex --environment Awesome --autostart --search-paths "${XDG_CONFIG_HOME:-$HOME/.config}/autostart:${XDG_CONFIG_DIRS:-/etc/xdg}/autostart";'
--     )


-- Signal complains otherwise
-- awful.spawn.with_shell("alias signal-desktop='signal-desktop --password-store=gnome-libsecret'")
