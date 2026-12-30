# goose: its binary lies next to this file; loaded by aio_sandbox.sh
if [[ -f ${rules%/*}/aio_harness/goose ]]; then
  mount+=(-v "${rules%/*}/aio_harness/goose:/usr/local/bin/goose:ro")
  env+=(-e "OPENAI_HOST=http://$llm_host:$llm_port" -e OPENAI_BASE_PATH=v1/chat/completions -e OPENAI_API_KEY=local
    -e GOOSE_PROVIDER=openai -e "GOOSE_MODEL=$model" -e GOOSE_MODE=auto
    ${LLM_CONTEXT:+-e "GOOSE_CONTEXT_LIMIT=$LLM_CONTEXT" -e "GOOSE_MAX_TOKENS=$((LLM_CONTEXT / 4))"}
    -e GOOSE_DISABLE_KEYRING=1 -e GOOSE_DISABLE_SESSION_NAMING=true -e GOOSE_TELEMETRY_ENABLED=false)
fi
