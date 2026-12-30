#!/usr/bin/env bash
# aio_sandbox.sh            open the web UI in your browser; $PWD is /workspace
# aio_sandbox.sh CMD...     run CMD in it, e.g. bash (TTY only when there is one, so pipes work)
# aio_sandbox.sh url|stop   print the web UI URL | remove the sandbox
# aio_sandbox.sh shot       select a screen area, then paste (Ctrl+Shift+V) in OpenCode to attach it
# aio_sandbox.sh update     pull the newest image; stop and start a sandbox to use it
#
# LLM_BACKEND       ollama (default), llama-server, strata or vllm; started if needed, stopped with the last sandbox
# LLM_GENERAL_MODEL  model to use; the agents get it when the sandbox is created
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
# aio_isolation/    next to this script: the container (podman.sh) and the VM (kata.sh), each with its firewall
# aio_harness/      next to this script: one file per agent program (opencode.sh, goose.sh) with its settings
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
page=${rules%/*}/page # quick browser use, for the agents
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

# engine, box_opts, box_started and box_stopped: everything that differs between the two
source "${rules%/*}/aio_isolation/$([[ $vm ]] && echo kata || echo podman).sh"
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

[[ ${1-} == update ]] && exec podman pull "$image"

if [[ ${1-} == stop ]]; then
  engine rm -f "$name" || true
  box_stopped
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
  mount=(-v "$shots:/shots:ro")
  [[ -f $page ]] && mount+=(-v "$page:/usr/local/bin/page:ro")
  llm_host=$(box_llm_host)
  vision='"attachment":true,"modalities":{"input":["text","image"],"output":["text"]}'
  if [[ $backend == ollama ]] && ! curl -s "http://127.0.0.1:$llm_port/api/show" -d '{"model":"'"$model"'"}' | grep -q '"vision"'; then vision=; fi
  thinking=
  if [[ $backend == strata ]]; then
    model=$(curl -s "http://127.0.0.1:$llm_port/v1/models" | grep -oP '"id": *"\K[^"]+' | head -1)
    thinking=${LLM_THINKING:+',"options":{"reasoning_budget_tokens":'$LLM_THINKING'}'}
    [[ ${LLM_ARGS-} == *"--vision off"* ]] && vision=
  fi
  env=()
  for f in "${rules%/*}"/aio_harness/*.sh; do source "$f"; done # each adds its settings to env, and its files to mount
  box_opts
  engine run -d --name "$name" "${opts[@]}" --shm-size 2g --memory "$mem" \
    -e "OLLAMA_HOST=http://$llm_host:$llm_port" -e "LLM_BASE_URL=http://$llm_host:$llm_port/v1" \
    ${jev:+-e "JEV_URL=http://$llm_host:$jev_port" -e "JEV_MODEL=$jev"} \
    "${env[@]}" ${SANDBOX_API_KEY:+-e "SANDBOX_API_KEY=$SANDBOX_API_KEY"} \
    -p 127.0.0.1::8080 -e WORKSPACE=/workspace -v "$PWD:/workspace" "${mount[@]}" \
    "$image" >/dev/null
  box_started
fi

until curl -sfo /dev/null -H "X-AIO-API-Key: ${SANDBOX_API_KEY-}" "$(url)/v1/docs"; do
  running || { echo "sandbox died on startup" >&2; engine logs "$name" 2>&1 | tail -20 >&2; exit 1; }
  sleep 1
done

# dashboard: open OpenCode instead of VS Code next to VNC
engine exec -u 0 "$name" sed -i -e 's/active: codeEnabled/active: false/' \
  -e '/^ *opencode: {/,/active:/s/active: false/active: true/' \
  -e "s/\['code', 'vnc'\]/['opencode', 'vnc']/" /opt/aio/index.html ||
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
