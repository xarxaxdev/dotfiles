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


# laptop
ts_exitnode() {
  case "$1" in
    vps)  tailscale set --exit-node=vps ;;
    home) tailscale set --exit-node=homelab ;;
    off)  tailscale set --exit-node= ;;
  esac
  whats_my_ip
}

# VPS only
hs() {
  local t=-i
  [ -t 1 ] && t=-it
  podman exec $t headscale headscale "$@"
}
hskey() { hs preauthkeys create --user "$1" --expiration "${2:-1h}"; }

if podman container exists headscale 2>/dev/null; then
  source <(hs completion bash 2>/dev/null)
  complete -F __start_headscale hs
fi
