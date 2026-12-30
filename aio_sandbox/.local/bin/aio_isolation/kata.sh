# the sandbox as a VM, with Kata Containers (nerdctl and containerd, uses sudo); loaded by aio_sandbox.sh
marker=$run/$name.vm; name=$name-vm
engine() { sudo nerdctl "$@"; }
sudo systemctl start containerd

box_llm_host() { engine network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}'; }

# firewall on the host's side of the VM's network, out of its reach
guard_vm() {
  [[ ${AIO_LAN-} ]] && return
  sudo nft -f - <<EOF
add table inet aio_vm
delete table inet aio_vm
table inet aio_vm {
  set tried4 { type ipv4_addr; flags dynamic; size 1024; }
  set tried6 { type ipv6_addr; flags dynamic; size 1024; }
  chain in {
    type filter hook prerouting priority -150;
    iifname != "nerdctl0" accept
    ct state established,related accept
    meta l4proto ipv6-icmp accept
    ip daddr $llm_host tcp dport { $llm_port${jev:+, $jev_port} } accept
    th dport 53 accept
    ip daddr { 224.0.0.0/4, 255.255.255.255 } drop
    ip6 daddr ff00::/8 drop
    ip daddr { 10.0.0.0/8, 100.64.0.0/10, 127.0.0.0/8, 169.254.0.0/16, 172.16.0.0/12, 192.168.0.0/16 } add @tried4 { ip daddr } drop
    ip6 daddr { ::1, fc00::/7, fe80::/10 } add @tried6 { ip6 daddr } drop
  }
}
EOF
}

# pass the VM the host's LLM server, and kill it if the rules above caught something
watch_vm() {
  sudo -v # ask here if needed: a prompt in the background would fight the ones below
  (
    trap '' HUP
    for p in "$llm_port" ${jev:+"$jev_port"}; do
      socat "TCP-LISTEN:$p,bind=$llm_host,reuseaddr,reuseport,fork" "TCP:127.0.0.1:$p" &
    done
    hit=$(sudo -n bash -c '
      while [[ $(nerdctl container inspect -f "{{.State.Running}}" "$1" 2>/dev/null) == true ]]; do
        if nft list table inet aio_vm 2>/dev/null | grep -oP "elements = \{ \K[^ }]+"; then
          nerdctl ps -q --filter name=aio- | xargs -r nerdctl rm -f >/dev/null
          nft delete table inet aio_vm; systemctl stop containerd; break
        fi
        sleep 1
      done' _ "$name")
    kill $(jobs -p)
    [[ $hit ]] || exit 0
    msg="killed all VM sandboxes ($PWD): one tried to reach $hit"
    echo "$(date '+%F %T') $msg" >>"$state/aio_sandbox.log"
    rm -f "$run"/aio-*.vm
    notify-send -u critical "AIO sandbox" "$msg"
  ) >/dev/null 2>&1 </dev/null &
}

box_opts() {
  # copy podman's image over when it is new or was updated
  local id; id=$(podman image inspect -f '{{.Id}}' "$image" 2>/dev/null || true)
  if [[ $id && $id != "$(cat "$state/aio_vm_image" 2>/dev/null)" ]]; then
    echo "copying the image for the VM" >&2
    podman save "$image" | engine load >/dev/null && echo "$id" >"$state/aio_vm_image"
  fi
  guard_vm || { echo "could not block the local network" >&2; exit 1; }
  engine rm -f "$name" >/dev/null 2>&1 || true # nerdctl has no -d --rm, so clear a stopped one here
  opts=(--runtime io.containerd.kata.v2 --cpus "${AIO_CPUS:-4}")
}

box_started() { touch "$marker"; watch_vm; }

box_stopped() {
  rm -f "$marker"
  if [[ -z $(engine ps -q --filter name=aio-) ]]; then
    sudo nft delete table inet aio_vm 2>/dev/null || true
    sudo systemctl stop containerd
    pkill -f "^socat TCP-LISTEN:($llm_port|$jev_port)," || true
  fi
}
