#!/usr/bin/env bash
# One-shot start on a fresh Linux machine: Node 24, dependencies, build, API key, then the web UI.
#   ./start-here.sh            first run (about 5-10 minutes), later runs are fast
#   ./start-here.sh --local    same, but use the local uncensored model instead of the DeepSeek API
# Extra arguments after the mode go to dsh (e.g. --no-open --port 5180). SKIP_BUILD=1 skips install and build.
set -euo pipefail
cd "$(dirname "$0")"
MODE=hosted; [ "${1:-}" = "--local" ] && { MODE=local; shift; }

node_major() { node -p 'process.versions.node.split(".")[0]' 2>/dev/null || echo 0; }
if [ "$(node_major)" -lt 24 ]; then
  echo "Node 24+ needed; installing with nvm into your home folder (no sudo)..."
  export NVM_DIR="${NVM_DIR:-$HOME/.nvm}"
  [ -s "$NVM_DIR/nvm.sh" ] || curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.1/install.sh | bash
  # shellcheck disable=SC1091
  . "$NVM_DIR/nvm.sh"; nvm install 24; nvm use 24
fi
[ "$(node_major)" -ge 24 ] || { echo "Node 24 still not active; open a new terminal and re-run." >&2; exit 1; }

if [ "${SKIP_BUILD:-0}" != 1 ]; then
  command -v pnpm >/dev/null || corepack enable
  pnpm install --frozen-lockfile
  pnpm run build:artifacts
fi

if [ "$MODE" = hosted ] && [ -z "${DEEPSEEK_API_KEY:-}" ] && ! grep -qs '^DEEPSEEK_API_KEY=.' .env; then
  read -rsp "Paste your DeepSeek API key (hidden): " K; echo
  (umask 077; printf 'DEEPSEEK_API_KEY=%s\n' "$K" > .env); unset K
  echo "Saved to .env (only you can read it)."
fi

echo "Starting the web UI; open the printed 'dsh web:' link if the browser does not open."
if [ "$MODE" = local ]; then exec ./run-dsh.sh --local --profile web "$@"; fi
exec ./run-dsh.sh --profile web "$@"
