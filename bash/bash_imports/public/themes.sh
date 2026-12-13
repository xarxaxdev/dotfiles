# Window title (X terminals, tmux, screen). Appended once, so it never clobbers PROMPT_COMMAND.
case $TERM in
    xterm*|rxvt*|Eterm*|aterm|kterm|gnome*|interix|konsole*)
        _prompt_hook() { printf '\033]0;%s@%s:%s\007' "$USER" "${HOSTNAME%%.*}" "${PWD/#$HOME/\~}"; } ;;
    screen*|tmux*)
        _prompt_hook() { printf '\033_%s@%s:%s\033\\' "$USER" "${HOSTNAME%%.*}" "${PWD/#$HOME/\~}"; } ;;
esac
if declare -F _prompt_hook >/dev/null && [[ $PROMPT_COMMAND != *_prompt_hook* ]]; then
    PROMPT_COMMAND="_prompt_hook${PROMPT_COMMAND:+; $PROMPT_COMMAND}"
fi

export QTWEBENGINE_CHROMIUM_FLAGS="--force-dark-mode"

# Keyboard layout segment:
#   Linux console     -> console keymap from /etc/vconsole.conf
#   graphical session -> $XDG_RUNTIME_DIR/kblayout, written by the WM (awesome/kblayout.lua)
#   SSH / otherwise   -> nothing (the client's layout applies, not ours)
_kbd_tty=$(tty 2>/dev/null)
_kbd_layout() {
    local l
    if [[ $_kbd_tty == /dev/tty[0-9]* ]]; then
        [[ -r /etc/vconsole.conf ]] && l=$(sed -n 's/^KEYMAP="\{0,1\}\([^"]*\)"\{0,1\}/\1/p' /etc/vconsole.conf)
    elif [[ -n ${XDG_RUNTIME_DIR-} && -r $XDG_RUNTIME_DIR/kblayout ]]; then
        l=$(<"$XDG_RUNTIME_DIR/kblayout")
    fi
    [[ -n $l ]] && printf '[%s] ' "${l^^}"
}

# Colors only when the terminal supports them
_use_color=false
if [[ -t 1 ]] && command -v tput >/dev/null && (( $(tput colors 2>/dev/null || echo 0) >= 8 )); then
    _use_color=true
fi

if $_use_color; then
    if command -v dircolors >/dev/null; then
        if   [[ -r ~/.dir_colors ]];   then eval "$(dircolors -b ~/.dir_colors)"
        elif [[ -r /etc/DIR_COLORS ]]; then eval "$(dircolors -b /etc/DIR_COLORS)"
        fi
    fi

    if (( EUID == 0 )); then
        PS1='\[\e[1;31m\]$(_kbd_layout)\[\e[0m\]\t \[\e[1;31m\][\h\[\e[1;36m\] \W\[\e[1;31m\]]\$\[\e[0m\] '
    else
        PS1='\[\e[1;31m\]$(_kbd_layout)\[\e[0m\]\t \[\e[1;32m\][\u@\h\[\e[1;37m\] \W\[\e[1;32m\]]\$\[\e[0m\] '
    fi

    alias ls='ls --color=auto'
    alias grep='grep --color=auto'
else
    if (( EUID == 0 )); then PS1='\u@\h \W \$ '; else PS1='\u@\h \w \$ '; fi
fi
unset _use_color
