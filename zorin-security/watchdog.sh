#!/usr/bin/env bash
# Run hourly by zorin-security-watchdog.timer: logs state, and ONLY repairs the firewall if it was switched off.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib.sh"
need_root
if command -v ufw >/dev/null && ufw status | grep -q inactive && [ -f "$BACKUP_DIR/.enforced" ]; then
  log WARN "firewall was turned off by something; re-enabling"; ufw --force enable >/dev/null
  net_ok || { log ERROR "internet failed after re-enable; disabling again"; ufw --force disable >/dev/null; }
fi
"$HERE/audit.sh" >/dev/null
