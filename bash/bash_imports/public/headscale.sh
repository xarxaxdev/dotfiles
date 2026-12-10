# everywhere
whats_my_ip() {
  echo "public:    $(curl -s https://ifconfig.me)"
  echo "tailscale: $(tailscale ip -4 2>/dev/null)"
}

headscale_join() {
  local host=${1:-$(hostname)} role=${2:-} key flags=()
  read -rsp "headscale preauth key: " key; echo
  [[ -n $key ]] || { echo "no key" >&2; return 1; }
  if [[ $role == exit ]]; then
    printf 'net.ipv4.ip_forward=1\nnet.ipv6.conf.all.forwarding=1\n' \
      | sudo tee /etc/sysctl.d/99-tailscale.conf >/dev/null
    sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
    flags+=(--advertise-exit-node)
  fi
  sudo tailscale up --login-server https://headscale.xarxax.xyz \
    --authkey "$key" --hostname="$host" "${flags[@]}"
}

# Tailscale / headscale client helpers (source from your bash functions file)

# ts_join [hostname] [exit]  -> join headscale with a pre-auth key (from: hskey <ID> 30m on the VPS)
ts_join() {
  local host=${1:-$(hostname)} key
  read -rsp "pre-auth key: " key; echo
  sudo tailscale up --reset --login-server https://headscale.xarxax.xyz \
    --authkey "$key" --hostname="$host" || return 1
  sudo tailscale set --operator="$USER"
  if [[ ${2:-} == exit ]]; then ts_offer_exitnode; fi
}

# Which public IP am I on? Run it to check whether an exit node is active.
ts_ip() {
  echo "v4: $(wget -qO- -T 5 https://ifconfig.me 2>/dev/null || echo unreachable)"
  echo "v6: $(wget -qO- -T 5 -6 https://ifconfig.me 2>/dev/null || echo unreachable)"
}

# Use a machine as my exit node: ts_choose_exitnode vps|home|off
ts_choose_exitnode() {
  case "$1" in
    vps)  tailscale set --exit-node=vps ;;
    home) tailscale set --exit-node=homelab;;
    off)  tailscale set --exit-node= ;;
    *)    echo "usage: ts_choose_exitnode vps|home|off" >&2; return 1 ;;
  esac
  ts_ip
}

# Make THIS machine an exit node (enables IP forwarding, advertises it).
# To make this effective remember that the headscale server must
# hs nodes list  # find the exit node's ID
# hs nodes approve-routes --identifier <ID> --routes 0.0.0.0/0,::/0
ts_offer_exitnode() {
  printf 'net.ipv4.ip_forward=1\nnet.ipv6.conf.all.forwarding=1\n' \
    | sudo tee /etc/sysctl.d/99-tailscale.conf >/dev/null
  sudo sysctl -p /etc/sysctl.d/99-tailscale.conf
  # let ufw forward traffic coming in from the tailnet (only if ufw is active)
  if command -v ufw >/dev/null && sudo ufw status | grep -q "Status: active"; then
    sudo ufw route allow in on tailscale0
  fi
  sudo tailscale set --advertise-exit-node
  echo "now approve on the VPS: hs nodes approve-routes --identifier <ID> --routes 0.0.0.0/0,::/0"
}

# Stop offering this machine as an exit node. Disables ip forwarding
ts_revoke_exitnode() {
  sudo tailscale set --advertise-exit-node=false
  sudo rm -f /etc/sysctl.d/99-tailscale.conf
  if command -v ufw >/dev/null && sudo ufw status | grep -q "Status: active"; then
    sudo ufw route delete allow in on tailscale0
  fi
  echo "forwarding stays on until reboot (or: sudo sysctl -w net.ipv4.ip_forward=0 net.ipv6.conf.all.forwarding=0)"
}
  



# VPS only
hs() {
  local t=-i
  [ -t 1 ] && t=-it
  podman exec $t headscale headscale "$@"
}
if declare -F hs >/dev/null; then
  _hs_lazy() {
    source <(hs completion bash 2>/dev/null)
    complete -F __start_headscale hs
    return 124
  }
  complete -F _hs_lazy hs
fi

hskey() { hs preauthkeys create --user "$1" --expiration "${2:-1h}"; }

if podman container exists headscale 2>/dev/null; then
  source <(hs completion bash 2>/dev/null)
  complete -F __start_headscale hs
fi
