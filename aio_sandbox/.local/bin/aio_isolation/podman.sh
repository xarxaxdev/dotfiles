# the sandbox as a rootless podman container; loaded by aio_sandbox.sh
engine() { podman "$@"; }

box_llm_host() { echo 127.0.0.1; }

# firewall in the container's own network, which it has no rights to change
guard() {
  local pid; pid=$(podman inspect -f '{{.State.Pid}}' "$name")
  podman unshare nsenter -t "$pid" -n nft -f - <<'EOF' || return
table inet guard {
  set tried4 { type ipv4_addr; flags dynamic; size 1024; }
  set tried6 { type ipv6_addr; flags dynamic; size 1024; }
  chain out {
    type filter hook output priority 0;
    oif lo accept
    ct state established,related accept
    meta l4proto ipv6-icmp accept
    th dport 53 accept
    ip daddr { 224.0.0.0/4, 255.255.255.255 } drop comment "Chrome looking for devices"
    ip6 daddr ff00::/8 drop
    ip daddr { 10.0.0.0/8, 100.64.0.0/10, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16 } add @tried4 { ip daddr } drop
    ip6 daddr { fc00::/7, fe80::/10 } add @tried6 { ip6 daddr } drop
  }
}
EOF
  name=$name dir=$PWD pid=$pid setsid bash -c '
    hit=$(podman unshare nsenter -t "$pid" -n bash -c "while [[ -d /proc/$pid ]]; do
      nft list table inet guard | grep -oP \"elements = \{ \K[^ }]+\" && break; sleep 1; done")
    [[ $hit ]] || exit
    podman kill "$name"
    msg="killed $name ($dir): it tried to reach $hit"
    echo "$(date "+%F %T") $msg" >>"${XDG_STATE_HOME:-$HOME/.local/state}/aio_sandbox.log"
    notify-send -u critical "AIO sandbox" "$msg"' >/dev/null 2>&1 </dev/null &
}

box_opts() {
  opts=(--rm --userns "keep-id:uid=$uid,gid=$uid" --user 0 --network "pasta:-T,$llm_port${jev:+,-T,$jev_port}")
}

box_started() {
  [[ ${AIO_LAN-} ]] || guard || { podman rm -f "$name" >/dev/null; echo "could not block the local network" >&2; exit 1; }
}

box_stopped() { :; }
