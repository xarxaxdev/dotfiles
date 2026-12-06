alias kitty="kitty --start-as maximized"
if [[ $TERM == xterm-kitty ]] && command -v kitten >/dev/null; then
    alias ssh="kitten ssh"
    alias mpv='mpv --vo=kitty --vo-kitty-use-shm=yes'
fi

# lf: cd to the directory you quit in; flags like -version still print normally
lf() {
  local dir
  dir=$(command lf -print-last-dir "$@") || return
  if [[ -d $dir ]]; then cd -- "$dir"
  elif [[ -n $dir ]]; then printf '%s\n' "$dir"
  fi
}

vroom() (
  RELOAD='reload:rg --column --color=always  --hidden  -g "!.git/" --encoding=utf-8 --smart-case {q} || :'
  OPENER='if [[ $FZF_SELECT_COUNT -eq 0 ]]; then
            vim {1} +{2}     # No selection. Open the current line in Vim.
          else
            vim +cw -q {+f}  # Build quickfix list for the selected items.
          fi'
  while true; do
  fzf --phony --ansi --multi \
      --bind "start:$RELOAD" --bind "change:$RELOAD" \
      --bind "enter:become:$OPENER" \
      --bind "ctrl-o:execute:$OPENER" \
      --bind 'alt-a:select-all,alt-d:deselect-all,ctrl-/:toggle-preview' \
      --delimiter : \
      --preview 'bat --style=full --color=always --highlight-line {2} {1}' \
      --preview-window '~4,+{2}+4/3,<80(up)' \
      --query "$*" 

   [[ $? -ne 0 ]] && break  # Esc/Ctrl-C leaves the loop; closing vim returns to the search
  done

)

