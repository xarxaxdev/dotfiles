#
# ~/.bashrc: interactive shells only (environment lives in ~/.profile)
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

# bash-completion framework (stowed copy): once, before anything registers completions
_xdg_data=${XDG_DATA_HOME:-$HOME/.local/share}
if [[ -z ${BASH_COMPLETION_VERSINFO-} && -r $_xdg_data/bash-completion/bash_completion ]]; then
    . "$_xdg_data/bash-completion/bash_completion"
fi


# personal config: public first, then private; alphabetical within each directory
import_scripts() {
    local f restore
    restore=$(shopt -p globstar nullglob)   # remember the caller's settings
    shopt -s globstar nullglob
    for f in ~/bash_imports/{public,private}/**/*.sh; do
        [[ -r $f ]] && . "$f"
    done
    eval "$restore"
}
import_scripts
unset -f import_scripts


# fzf keybindings + completion (Ctrl-R, Ctrl-T, Alt-C): keep last so nothing rebinds them
[[ -r $_xdg_data/fzf/fzf.bash ]] && . "$_xdg_data/fzf/fzf.bash"
unset _xdg_data



for f in pass passmenu passmenu-otp update_pass; do
  alias "$f" &>/dev/null && unalias "$f"
done


pass() { echo "you should use passage!"; }
passmenu() { echo "you should use passage!"; }
passmenu_otp() { echo "you should use passage!"; }
update_pass() { echo "you should use passage!"; }

