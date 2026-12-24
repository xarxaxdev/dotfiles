alias idrive='/opt/IDriveForLinux/bin/idrive'
alias screenkey="screenkey -s small"
alias reload_awesome="echo 'awesome.restart()' | awesome-client" # for when I break my awesome.config
# TEST CONFIG NOT BROKEN
alias test_awesome='Xephyr :5 & sleep 1 ; DISPLAY=:5 awesome'

alias reload_somewm='somewm-client reload'
# TEST CONFIG NOT BROKEN
alias test_somewm='somewm --check ~/.config/somewm/rc.lua && somewm-client test start --config ~/.config/somewm/rc.lua'



