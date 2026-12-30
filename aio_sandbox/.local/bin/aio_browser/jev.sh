# start the small decision model in its own ollama; loaded by aio_sandbox.sh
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
