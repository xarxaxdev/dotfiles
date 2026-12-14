alias kitty="kitty --start-as maximized"
if [[ $TERM == xterm-kitty ]] && command -v kitten >/dev/null; then
    alias ssh="kitten ssh"
    alias mpv='mpv --vo=kitty --vo-kitty-use-shm=yes'
fi

alias bad_apple_2='(d=${XDG_CACHE_HOME:-$HOME/.cache}/bad-apple-terminal; [[ -d $d ]] || { git clone -q https://github.com/xarxaxdev/Bad-Apple-Terminal "$d" && git -C "$d" checkout -q 8c037c1; } && cd "$d" && { [[ -f data.txt ]] || { npm ci --ignore-scripts && npm run extract && npm run build; }; } && node index)'

alias bad_apple='command -v tplay >/dev/null || cargo install --locked --git https://github.com/xarxaxdev/tplay; f=${XDG_CACHE_HOME:-$HOME/.cache}/bad_apple.mp4; [[ -f $f ]] || yt-dlp -f "b[ext=mp4]/b" -o "$f" https://www.youtube.com/watch?v=FtutLA63Cp8; tplay "$f"'

pull_key() {
  local url=https://raw.githubusercontent.com/xarxaxdev/dotfiles/main/ssh/.ssh/id_ed25519.pub k
  k=$(wget -qO- "$url") || { echo "fetch failed" >&2; return 1; }
  mkdir -p -m 700 ~/.ssh
  touch ~/.ssh/authorized_keys; chmod 600 ~/.ssh/authorized_keys
  grep -qxF "$k" ~/.ssh/authorized_keys || echo "$k" >> ~/.ssh/authorized_keys
}

sshscan() {
  local net=${1:-$(ip -4 -o addr show scope global "$(ip route show default | awk '{print $5; exit}')" | awk '{print $4; exit}')}
  nmap -p 22 --open -n "$net" --max-retries 2
}

gpg-unlock() {
  [[ -n $ZSH_VERSION ]] && setopt local_options null_glob
  local d=${GNUPGHOME:-$HOME/.gnupg} f pid force=0
  [[ $1 == -k ]] && force=1
  for f in "$d"/*.lock "$d"/public-keys.d/*.lock "$d"/'.#lk'* "$d"/public-keys.d/'.#lk'*; do
    [[ -e $f ]] || continue
    case $f in
      *.lock) pid=$(head -n1 "$f" | tr -dc 0-9) ;;  # dotlock: line 1 = pid
      *)      pid=${f##*.} ;;                       # .#lk0x….host.PID
    esac
    if [[ -n $pid ]] && kill -0 "$pid" 2>/dev/null; then
      ps -o pid=,args= -p "$pid"
      if (( force )); then kill "$pid"; sleep 0.5
      else echo "live holder $pid -> rerun with -k"; continue; fi
    fi
    rm -fv -- "$f"
  done
  gpgconf --kill all
}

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

