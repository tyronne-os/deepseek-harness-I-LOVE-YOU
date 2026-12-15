#!/usr/bin/env bash
# One launcher that sets every environment variable for you.
#   ./run-dsh.sh --profile web                 hosted DeepSeek API (key read from .env, never printed)
#   ./run-dsh.sh --local --profile web         local uncensored model via llama-server + local-model/messages-proxy.mjs
#   ./run-dsh.sh --profile headless "task"     any other dsh arguments pass straight through
set -euo pipefail
cd "$(dirname "$0")"
[ -n "${DSH_NODE_DIR:-}" ] && export PATH="$DSH_NODE_DIR:$PATH"
major=$(node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0)
[ "$major" -ge 24 ] || { echo "Node 24+ required (found: ${major:-none}). Install it, or set DSH_NODE_DIR to its bin folder." >&2; exit 1; }

if [ "${1:-}" = "--local" ]; then
  shift
  export DEEPSEEK_BASE_URL=http://127.0.0.1:8082 DEEPSEEK_API_KEY=local
  curl -sf http://127.0.0.1:8082/v1/models >/dev/null 2>&1 || echo "note: nothing answers on 127.0.0.1:8082; start ./local-model/start-local-server.sh and node local-model/messages-proxy.mjs 8082 first." >&2
  exec pnpm dsh --patch local-model/cordis.local.yml "$@"
fi

# Hosted: take the key from the environment, else .env (parsed, not sourced, so nothing in .env is executed).
if [ -z "${DEEPSEEK_API_KEY:-}" ] && [ -f .env ]; then
  DEEPSEEK_API_KEY=$(grep -m1 '^DEEPSEEK_API_KEY=' .env | cut -d= -f2- | tr -d '"'"'"'\r') || true
fi
[ -n "${DEEPSEEK_API_KEY:-}" ] || { echo "No DEEPSEEK_API_KEY found. Create .env with the hidden-prompt command first." >&2; exit 1; }
export DEEPSEEK_API_KEY
unset DEEPSEEK_BASE_URL
exec pnpm dsh "$@"
