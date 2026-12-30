# OpenCode: comes with the image; loaded by aio_sandbox.sh
[[ -f $rules ]] && mount+=(-v "$rules:/etc/aio/AGENTS.md:ro")
limit=${LLM_CONTEXT:+'"limit":{"context":'$LLM_CONTEXT',"input":'$((LLM_CONTEXT * 3 / 4))',"output":'$((LLM_CONTEXT / 4))'}'} # so OpenCode compacts in time
opencode='{"model":"'$backend/$model'","autoupdate":false,"instructions":["/etc/aio/AGENTS.md"],"enabled_providers":["'$backend'"],"provider":{"'$backend'":{
  "npm":"@ai-sdk/openai-compatible","options":{"baseURL":"http://'$llm_host:$llm_port'/v1"},"models":{"'$model'":{'$limit${limit:+${vision:+,}}$vision$thinking'}}}},
  "mcp":{"aio":{"type":"remote","url":"http://127.0.0.1:8080/mcp","oauth":false}},
  "tools":{"webfetch":false,"aio_*":false,"aio_browser_*":true,"aio_browser_click":false,"aio_browser_evaluate":false,"aio_browser_get_clickable_elements":false,"aio_browser_form_input_fill":false,"aio_browser_select":false,"aio_browser_press_key":false,"aio_browser_hover":false}}' # browse in the visible browser only
env+=(-e "OPENCODE_JSON=$opencode")
