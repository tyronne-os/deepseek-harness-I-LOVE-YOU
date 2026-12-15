#!/usr/bin/env bash
# Starts llama-server for the harness. Usage: ./start-local-server.sh /path/to/model.gguf [llama-server-binary]
set -euo pipefail
MODEL=${1:?path to .gguf}; BIN=${2:-llama-server}
exec "$BIN" -m "$MODEL" --jinja -c 32768 --port 8080 --host 127.0.0.1 --cache-reuse 256
