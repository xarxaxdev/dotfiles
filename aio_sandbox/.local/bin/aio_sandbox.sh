#!/usr/bin/env bash
# aio_sandbox.sh            open the web UI in your browser; $PWD is /workspace
# aio_sandbox.sh CMD...     run CMD in it, e.g. bash (TTY only when there is one, so pipes work)
# aio_sandbox.sh url|stop   print the web UI URL | remove the sandbox
# aio_sandbox.sh update     pull the newest image; stop and start a sandbox to use it
#
# LLM_BACKEND       ollama (default), llama-server or vllm; started if needed, stopped with the last sandbox
# LLM_GENERAL_MODEL  model to use; OpenCode gets it when the sandbox is created
#                   ollama: any ollama name; llama-server: hf.co/USER/REPO:QUANT; vllm: USER/REPO
# LLM_CONTEXT       context length in tokens
# LLM_KV_CACHE      KV cache type, e.g. q8_0 (not vllm)
# LLM_ARGS          extra flags for llama-server or vllm
# AGENTS.md         next to this script: rules for OpenCode in every project (optional)
set -euo pipefail

image=${AIO_IMAGE:-ghcr.io/agent-infra/sandbox:latest}
uid=${AIO_UID:-1000} # uid of "gem" in the image, mapped to your host user
mem=${AIO_MEM:-8g}
llm_port=${AIO_LLM_PORT:-11434} # host LLM server, same localhost port inside
rules=$(dirname "$(readlink -f "$0")")/AGENTS.md
name=aio-$(printf %s "$PWD" | cksum | cut -d' ' -f1) # one sandbox per directory

backend=${LLM_BACKEND:-ollama}
case $backend in
  ollama) health=api/version ;;
  llama-server) health=props ;;
  vllm) health=version ;;
  *) echo "LLM_BACKEND must be ollama, llama-server or vllm, not $backend" >&2; exit 1 ;;
esac
pidfile=${XDG_RUNTIME_DIR:-/tmp}/aio-$backend.pid
log=${pidfile%.pid}.log

url() { local addr; addr=$(podman port "$name" 8080/tcp); echo "http://localhost:${addr##*:}"; }

llm_up() { curl -sfo /dev/null "http://127.0.0.1:$llm_port/$health"; }

llm_serve() {
  local model=${LLM_GENERAL_MODEL-} ctx=${LLM_CONTEXT-} kv=${LLM_KV_CACHE-}
  case $backend in
    ollama) exec env OLLAMA_HOST="127.0.0.1:$llm_port" ${ctx:+OLLAMA_CONTEXT_LENGTH="$ctx"} \
      ${kv:+OLLAMA_KV_CACHE_TYPE="$kv" OLLAMA_FLASH_ATTENTION=1} setsid ollama serve ;;
    llama-server) exec setsid llama-server --host 127.0.0.1 --port "$llm_port" -hf "${model#hf.co/}" \
      ${ctx:+-c "$ctx"} ${kv:+-ctk "$kv" -ctv "$kv"} ${LLM_ARGS-} ;;
    vllm) exec setsid vllm serve "${model#hf.co/}" --served-model-name "$model" \
      --host 127.0.0.1 --port "$llm_port" ${ctx:+--max-model-len "$ctx"} ${LLM_ARGS-} ;;
  esac
}

[[ ${1-} == update ]] && exec podman pull "$image"

if [[ ${1-} == stop ]]; then
  podman rm -f "$name"
  if [[ -f $pidfile && -z $(podman ps -q --filter name=^aio-) ]]; then
    pkill -s "$(<"$pidfile")" || true # the server and its workers
    rm "$pidfile"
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
    kill -0 $! 2>/dev/null || { echo "$backend failed to start, see $log" >&2; exit 1; }
    sleep 1
  done
fi

echo "sandbox $name: $PWD (and everything under it) -> /workspace, read-write" >&2

if ! podman container exists "$name"; then
  model=${LLM_GENERAL_MODEL:?is not set, export it first}
  mount=(); [[ -f $rules ]] && mount=(-v "$rules:/etc/aio/AGENTS.md:ro")
  limit=${LLM_CONTEXT:+'"limit":{"context":'$LLM_CONTEXT',"output":'$((LLM_CONTEXT / 4))'}'} # so OpenCode compacts in time
  opencode='{"model":"'$backend/$model'","autoupdate":false,"instructions":["/etc/aio/AGENTS.md"],"enabled_providers":["'$backend'"],"provider":{"'$backend'":{
    "npm":"@ai-sdk/openai-compatible","options":{"baseURL":"http://127.0.0.1:'$llm_port'/v1"},"models":{"'$model'":{'$limit'}}}},
    "mcp":{"aio":{"type":"remote","url":"http://127.0.0.1:8080/mcp","oauth":false}},
    "tools":{"webfetch":false,"aio_*":false,"aio_browser_*":true}}' # browse in the visible browser only
  podman run -d --rm --name "$name" \
    --security-opt seccomp=unconfined --shm-size 2g --memory "$mem" \
    --userns "keep-id:uid=$uid,gid=$uid" --user 0 \
    --network "pasta:-T,$llm_port" -e "OLLAMA_HOST=http://127.0.0.1:$llm_port" \
    -e "LLM_BASE_URL=http://127.0.0.1:$llm_port/v1" \
    -e "OPENCODE_JSON=$opencode" \
    -p 127.0.0.1::8080 -e SANDBOX_API_KEY \
    -e WORKSPACE=/workspace -v "$PWD:/workspace" \
    "${mount[@]}" \
    "$image" >/dev/null
fi

until curl -sfo /dev/null -H "X-AIO-API-Key: ${SANDBOX_API_KEY-}" "$(url)/v1/docs"; do
  podman container exists "$name" || { echo "sandbox died on startup" >&2; exit 1; }
  sleep 1
done

# dashboard: open OpenCode instead of VS Code next to VNC
podman exec -u 0 "$name" sed -i -e 's/active: codeEnabled/active: false/' \
  -e '/^ *opencode: {/,/active:/s/active: false/active: true/' \
  -e "s/\['code', 'vnc'\]/['opencode', 'vnc']/" /opt/aio/index.html ||
  echo "could not change the default tabs" >&2

[[ ${1-} == url ]] && { url; exit; }
echo "web UI: $(url)" >&2

if ((! $#)); then
  setsid xdg-open "$(url)" >/dev/null 2>&1 &
  exit
fi

tty=(-i)
[[ -t 0 && -t 1 ]] && tty=(-it)
exec podman exec "${tty[@]}" ${LLM_GENERAL_MODEL:+-e "LLM_GENERAL_MODEL=$LLM_GENERAL_MODEL"} \
  -u gem -w /workspace "$name" "$@"
