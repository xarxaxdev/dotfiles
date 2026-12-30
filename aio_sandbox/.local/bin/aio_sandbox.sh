#!/usr/bin/env bash
# aio_sandbox.sh            open the web UI in your browser; $PWD is /workspace
# aio_sandbox.sh CMD...     run CMD in it, e.g. bash (TTY only when there is one, so pipes work)
# aio_sandbox.sh url|stop   print the web UI URL | remove the sandbox
# aio_sandbox.sh shot       select a screen area, then paste (Ctrl+Shift+V) in OpenCode to attach it
# aio_sandbox.sh update     pull the newest image; stop and start a sandbox to use it
#
# LLM_BACKEND       ollama (default), llama-server, strata or vllm; started if needed, stopped with the last sandbox
# LLM_GENERAL_MODEL  model to use; OpenCode gets it when the sandbox is created
#                   ollama: any ollama name; llama-server: hf.co/USER/REPO:QUANT; vllm: USER/REPO
# LLM_CONTEXT       context length in tokens
# LLM_KV_CACHE      KV cache type, e.g. q8_0 (not vllm)
# LLM_ARGS          extra flags for llama-server, strata (these pick its model: --family, --model) or vllm
# LLM_THINKING      most thinking tokens per answer (strata; llama-server has --reasoning-budget)
# LLM_JEV_MODEL     small decision model in ollama, e.g. tev1:0.8b: picks list options and links for the "page" command
# AIO_VM            1 or 0 answers the "hardened security" question (Kata VM, uses sudo) in advance
# AIO_CPUS          CPUs for the VM
# AIO_LAN=1         allow the local network; by default it is blocked and any attempt kills the sandbox
# voxtype           if installed, runs alongside the sandbox for local dictation
# AGENTS.md         next to this script: rules for OpenCode in every project (optional)
set -euo pipefail
[[ ${1-} == down ]] && set -- stop

image=${AIO_IMAGE:-ghcr.io/agent-infra/sandbox:latest}
uid=${AIO_UID:-1000} # uid of "gem" in the image, mapped to your host user
mem=${AIO_MEM:-8g}
llm_port=${AIO_LLM_PORT:-11434} # host LLM server, same localhost port inside
jev=${LLM_JEV_MODEL-}
jev_port=${AIO_JEV_PORT:-11435} # its own ollama, so any LLM_BACKEND can run next to it
rules=$(dirname "$(readlink -f "$0")")/AGENTS.md
page=${rules%/*}/page # quick browser use, for OpenCode
name=aio-$(printf %s "$PWD" | cksum | cut -d' ' -f1) # one sandbox per directory

run=${XDG_RUNTIME_DIR:-/tmp}
state=${XDG_STATE_HOME:-$HOME/.local/state}

shots=$run/aio-shots # every sandbox sees it as /shots, read-only
mkdir -p "$shots"

if [[ ${1-} == shot ]]; then
  file=$(date +%H%M%S).png
  if [[ ${WAYLAND_DISPLAY-} ]]; then
    area=$(slurp) && grim -g "$area" "$shots/$file" && wl-copy "/shots/$file"
  else
    maim -s "$shots/$file" && printf %s "/shots/$file" | xclip -selection clipboard
  fi
  exit
fi

ask_yn() { local a; read -rp "$1 [y/N] " a; [[ $a == [yY]* ]]; }

# a running sandbox keeps its kind ($name.vm marks a VM); only a new one asks
vm=
if [[ -e $run/$name.vm ]]; then vm=1
elif [[ ${1-} != @(stop|update) ]] && ! podman container exists "$name"; then
  if [[ ${AIO_VM-} ]]; then [[ $AIO_VM == 0 ]] || vm=1
  elif [[ -t 0 ]] && ask_yn "Hardened security? (virtualization with Kata Containers, needs sudo)"; then vm=1
  fi
fi

engine() { podman "$@"; }
if [[ $vm ]]; then
  marker=$run/$name.vm; name=$name-vm
  engine() { sudo nerdctl "$@"; }
  sudo systemctl start containerd
fi
running() { [[ $(engine container inspect -f '{{.State.Running}}' "$name" 2>/dev/null) == true ]]; }

backend=${LLM_BACKEND:-ollama}
case $backend in
  ollama) health=api/version ;;
  llama-server) health=props ;;
  strata) health=v1/models ;;
  vllm) health=version ;;
  *) echo "LLM_BACKEND must be ollama, llama-server, strata or vllm, not $backend" >&2; exit 1 ;;
esac
pidfile=$run/aio-$backend.pid
log=${pidfile%.pid}.log

url() { local addr; addr=$(engine port "$name" 8080/tcp); echo "http://localhost:${addr##*:}"; }

llm_up() { curl -sfo /dev/null "http://127.0.0.1:$llm_port/$health"; }

llm_serve() {
  local model=${LLM_GENERAL_MODEL-} ctx=${LLM_CONTEXT-} kv=${LLM_KV_CACHE-}
  case $backend in
    ollama) exec env OLLAMA_HOST="127.0.0.1:$llm_port" ${ctx:+OLLAMA_CONTEXT_LENGTH="$ctx"} \
      ${kv:+OLLAMA_KV_CACHE_TYPE="$kv" OLLAMA_FLASH_ATTENTION=1} setsid ollama serve ;;
    llama-server) exec setsid llama-server --host 127.0.0.1 --port "$llm_port" -hf "${model#hf.co/}" \
      ${ctx:+-c "$ctx"} ${kv:+-ctk "$kv" -ctv "$kv"} ${LLM_ARGS-} ;;
    strata) exec strata launch ${LLM_ARGS-} ${ctx:+--context "$ctx"} --access local --port "$llm_port" --yes --no-tui ;;
    vllm) exec setsid vllm serve "${model#hf.co/}" --served-model-name "$model" \
      --host 127.0.0.1 --port "$llm_port" ${ctx:+--max-model-len "$ctx"} ${LLM_ARGS-} ;;
  esac
}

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

# same for the VM, but on the host's side of its network, out of its reach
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

[[ ${1-} == update ]] && exec podman pull "$image"

if [[ ${1-} == stop ]]; then
  engine rm -f "$name" || true
  [[ $vm ]] && rm -f "$marker"
  if [[ $vm && -z $(engine ps -q --filter name=aio-) ]]; then
    sudo nft delete table inet aio_vm 2>/dev/null || true
    sudo systemctl stop containerd
    pkill -f "^socat TCP-LISTEN:($llm_port|$jev_port)," || true
  fi
  if [[ -z $(podman ps -q --filter name=^aio-) ]] && ! pgrep -f "^socat TCP-LISTEN:$llm_port" >/dev/null; then
    [[ $backend == strata && -f $pidfile ]] && { strata launch --stop || true; }
    for f in "$pidfile" "$run/aio-jev.pid" "$run/aio-voxtype.pid"; do
      [[ -f $f ]] || continue
      pkill -s "$(<"$f")" || true # the program and its workers
      rm "$f"
    done
    rm -f "$shots"/*.png
  fi
  exit
fi

if ! llm_up; then
  if [[ $backend != ollama && ${LLM_GENERAL_MODEL-} != */* ]]; then
    echo "$backend needs a Hugging Face name in LLM_GENERAL_MODEL, like USER/REPO" >&2; exit 1
  fi
  echo "starting $backend, log: $log" >&2
  llm_serve >"$log" 2>&1 </dev/null &
  echo $! >"$pidfile"
  until llm_up; do
    kill -0 $! 2>/dev/null || llm_up || { echo "$backend failed to start, see $log" >&2; exit 1; }
    sleep 1
  done
fi

if [[ $jev ]]; then
  export OLLAMA_HOST=127.0.0.1:$jev_port
  if ! curl -sfo /dev/null "$OLLAMA_HOST/api/version"; then
    setsid ollama serve >"$run/aio-jev.log" 2>&1 </dev/null &
    echo $! >"$run/aio-jev.pid"
    until curl -sfo /dev/null "$OLLAMA_HOST/api/version"; do
      kill -0 $! 2>/dev/null || { echo "ollama for $jev failed to start, see $run/aio-jev.log" >&2; exit 1; }
      sleep 1
    done
  fi
  ollama show "$jev" >/dev/null 2>&1 || ollama pull "$jev"
fi

echo "sandbox $name${vm:+ (Kata VM)}: $PWD (and everything under it) -> /workspace, read-write" >&2

if ! running; then
  model=${LLM_GENERAL_MODEL:?is not set, export it first}
  mount=(-v "$shots:/shots:ro"); [[ -f $rules ]] && mount+=(-v "$rules:/etc/aio/AGENTS.md:ro")
  [[ -f $page ]] && mount+=(-v "$page:/usr/local/bin/page:ro")
  [[ -f ${page%/*}/goose ]] && mount+=(-v "${page%/*}/goose:/usr/local/bin/goose:ro") # agent for scripts
  limit=${LLM_CONTEXT:+'"limit":{"context":'$LLM_CONTEXT',"input":'$((LLM_CONTEXT * 3 / 4))',"output":'$((LLM_CONTEXT / 4))'}'} # so OpenCode compacts in time
  llm_host=127.0.0.1
  [[ $vm ]] && llm_host=$(engine network inspect bridge --format '{{(index .IPAM.Config 0).Gateway}}')
  vision='"attachment":true,"modalities":{"input":["text","image"],"output":["text"]}'
  if [[ $backend == ollama ]] && ! curl -s "http://127.0.0.1:$llm_port/api/show" -d '{"model":"'"$model"'"}' | grep -q '"vision"'; then vision=; fi
  thinking=
  if [[ $backend == strata ]]; then
    model=$(curl -s "http://127.0.0.1:$llm_port/v1/models" | grep -oP '"id": *"\K[^"]+' | head -1)
    thinking=${LLM_THINKING:+',"options":{"reasoning_budget_tokens":'$LLM_THINKING'}'}
    [[ ${LLM_ARGS-} == *"--vision off"* ]] && vision=
  fi
  opencode='{"model":"'$backend/$model'","autoupdate":false,"instructions":["/etc/aio/AGENTS.md"],"enabled_providers":["'$backend'"],"provider":{"'$backend'":{
    "npm":"@ai-sdk/openai-compatible","options":{"baseURL":"http://'$llm_host:$llm_port'/v1"},"models":{"'$model'":{'$limit${limit:+${vision:+,}}$vision$thinking'}}}},
    "mcp":{"aio":{"type":"remote","url":"http://127.0.0.1:8080/mcp","oauth":false}},
    "permission":{"external_directory":"allow"},"tools":{"webfetch":false,"aio_*":false,"aio_browser_*":true,"aio_browser_click":false,"aio_browser_evaluate":false,"aio_browser_get_clickable_elements":false,"aio_browser_form_input_fill":false,"aio_browser_select":false,"aio_browser_press_key":false,"aio_browser_hover":false}}' # browse in the visible browser only
  if [[ $vm ]]; then
    # copy podman's image over when it is new or was updated
    id=$(podman image inspect -f '{{.Id}}' "$image" 2>/dev/null || true)
    if [[ $id && $id != "$(cat "$state/aio_vm_image" 2>/dev/null)" ]]; then
      echo "copying the image for the VM" >&2
      podman save "$image" | engine load >/dev/null && echo "$id" >"$state/aio_vm_image"
    fi
    guard_vm || { echo "could not block the local network" >&2; exit 1; }
    engine rm -f "$name" >/dev/null 2>&1 || true # nerdctl has no -d --rm, so clear a stopped one here
    opts=(--runtime io.containerd.kata.v2 --cpus "${AIO_CPUS:-4}")
  else
    opts=(--rm --userns "keep-id:uid=$uid,gid=$uid" --user 0 --network "pasta:-T,$llm_port${jev:+,-T,$jev_port}")
  fi
  engine run -d --name "$name" "${opts[@]}" --shm-size 2g --memory "$mem" \
    -e "OLLAMA_HOST=http://$llm_host:$llm_port" -e "LLM_BASE_URL=http://$llm_host:$llm_port/v1" \
    ${jev:+-e "JEV_URL=http://$llm_host:$jev_port" -e "JEV_MODEL=$jev"} \
    -e "OPENCODE_JSON=$opencode" ${SANDBOX_API_KEY:+-e "SANDBOX_API_KEY=$SANDBOX_API_KEY"} \
    -p 127.0.0.1::8080 -e WORKSPACE=/workspace -v "$PWD:/workspace" "${mount[@]}" \
    "$image" >/dev/null
  if [[ $vm ]]; then touch "$marker"; watch_vm
  else [[ ${AIO_LAN-} ]] || guard || { podman rm -f "$name" >/dev/null; echo "could not block the local network" >&2; exit 1; }
  fi
fi

until curl -sfo /dev/null -H "X-AIO-API-Key: ${SANDBOX_API_KEY-}" "$(url)/v1/docs"; do
  running || { echo "sandbox died on startup" >&2; engine logs "$name" 2>&1 | tail -20 >&2; exit 1; }
  sleep 1
done

# dashboard: open the terminal instead of VS Code next to VNC
engine exec -u 0 "$name" sed -i -e 's/active: codeEnabled/active: false/' \
  -e '/^ *terminal: {/,/active:/s/active: false/active: true/' \
  -e "s/\['code', 'vnc'\]/['vnc', 'terminal']/" /opt/aio/index.html ||
  echo "could not change the default tabs" >&2

[[ ${1-} == url ]] && { url; exit; }
echo "web UI: $(url)" >&2

if command -v voxtype >/dev/null && ! pgrep -x voxtype >/dev/null; then
  setsid voxtype daemon >"$run/aio-voxtype.log" 2>&1 </dev/null &
  echo $! >"$run/aio-voxtype.pid"
fi

if ((! $#)); then
  setsid xdg-open "$(url)" >/dev/null 2>&1 &
  exit
fi

tty=(-i)
[[ -t 0 && -t 1 ]] && tty=(-it)
engine exec "${tty[@]}" ${LLM_GENERAL_MODEL:+-e "LLM_GENERAL_MODEL=$LLM_GENERAL_MODEL"} \
  -u gem -w /workspace "$name" "$@"
