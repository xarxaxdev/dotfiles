alias kitty="kitty --start-as maximized"
if [[ $TERM == xterm-kitty ]] && command -v kitten >/dev/null; then
    alias ssh="kitten ssh"
    alias mpv='mpv --vo=kitty --vo-kitty-use-shm=yes'
fi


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


join_headscale() {
  [[ -r /dev/tty ]] || return 0
  tailscale status >/dev/null 2>&1 && return 0   # already joined
  local key
  read -rsp "headscale preauth key (empty to skip): " key < /dev/tty; echo
  [[ -n $key ]] || return 0
  sudo tailscale up --login-server https://headscale.xarxax.xyz --authkey "$key"
}

hs() { podman exec headscale headscale "$@"; }
hsn() { hs nodes list; }
hsu() { hs users list; }
hskey() { hs preauthkeys create --user "$1" --expiration "${2:-1h}"; }

alias ts='tailscale'
alias tsx='tailscale set --exit-node='
tsexit() { tailscale set --exit-node="$1"; }   

exitnode() {
  case "$1" in
    vps)  tailscale set --exit-node=vps ;;
    home) tailscale set --exit-node=homelab ;;
    off)  tailscale set --exit-node= ;;
  esac
  whats_my_ip
}

