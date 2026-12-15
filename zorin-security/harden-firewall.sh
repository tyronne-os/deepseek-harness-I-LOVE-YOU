#!/usr/bin/env bash
# Default-deny inbound firewall for Zorin OS (ufw). Outbound stays open so internet never drops.
# Usage: sudo ./harden-firewall.sh [--apply] [--allow-from CIDR]... [--disable-cups-browsed]
# Without --apply this only prints the plan (dry run).
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib.sh"
APPLY=0; ALLOW=(); CUPSB=0
while [ $# -gt 0 ]; do case $1 in
  --apply) APPLY=1;; --allow-from) ALLOW+=("$2"); shift;; --disable-cups-browsed) CUPSB=1;;
  *) echo "unknown option $1"; exit 2;; esac; shift; done

# Inbound ports commonly probed/exploited. Denied explicitly so attempts are logged by name.
DENY_TCP="22 23 135 139 445 3389 5900 631 2049 111"
DENY_UDP="137 138 1900 5353 631 111"

plan() {
  echo "PLAN:"
  echo "  ufw default deny incoming / deny routed / allow outgoing; allow loopback; logging low"
  echo "  deny inbound tcp: $DENY_TCP"; echo "  deny inbound udp: $DENY_UDP"
  [ ${#ALLOW[@]} -gt 0 ] && echo "  allow inbound only from: ${ALLOW[*]}" || echo "  allow inbound from: nobody"
  [ $CUPSB -eq 1 ] && echo "  stop+disable cups-browsed (remote printer auto-add; CUPS itself untouched)"
  echo "  touches NONE of: $PROTECTED_SERVICES"
}
plan
[ $APPLY -eq 1 ] || { echo; echo "Dry run only. Re-run with --apply to enforce."; exit 0; }
need_root

net_ok || { log ERROR "no working internet BEFORE changes; refusing to touch the firewall"; exit 1; }
desktop_ok || { log ERROR "desktop/display-manager not healthy BEFORE changes; refusing"; exit 1; }
command -v ufw >/dev/null || { log INFO "installing ufw"; apt-get install -y ufw >/dev/null || { log ERROR "ufw install failed"; exit 1; }; }

mkdir -p "$BACKUP_DIR"; TS=$(date +%Y%m%d-%H%M%S); BK=$BACKUP_DIR/ufw-$TS.tar.gz
tar czf "$BK" /etc/ufw /etc/default/ufw 2>/dev/null; WAS=$(ufw status | head -1)
log INFO "backup saved $BK (previous: $WAS)"

rollback() {
  log WARN "ROLLING BACK to $BK"
  ufw --force disable >/dev/null 2>&1; tar xzf "$BK" -C / 2>/dev/null
  case "$WAS" in *inactive*) ufw --force disable >/dev/null 2>&1;; *) ufw --force reload >/dev/null 2>&1;; esac
  net_ok && log INFO "rollback complete, internet OK" || log ERROR "rollback done but internet check failed"
}

ufw --force reset >/dev/null
ufw default deny incoming >/dev/null; ufw default deny routed >/dev/null; ufw default allow outgoing >/dev/null
ufw allow in on lo >/dev/null
for c in "${ALLOW[@]}"; do ufw allow from "$c" >/dev/null; log INFO "allowed inbound from $c"; done
for p in $DENY_TCP; do ufw deny in proto tcp to any port "$p" >/dev/null; done
for p in $DENY_UDP; do ufw deny in proto udp to any port "$p" >/dev/null; done
ufw logging low >/dev/null
sed -i 's/^IPV6=.*/IPV6=yes/' /etc/default/ufw
ufw --force enable >/dev/null && log INFO "ufw enabled"

# Safety gate 1: connectivity + desktop must still be fine right now.
sleep 3
if ! net_ok || ! desktop_ok; then rollback; log ERROR "post-check failed; firewall reverted"; exit 1; fi

if [ $CUPSB -eq 1 ] && systemctl list-unit-files cups-browsed.service >/dev/null 2>&1; then
  systemctl disable --now cups-browsed >/dev/null 2>&1 && log INFO "cups-browsed disabled (CUPS left running)"
fi

# Safety gate 2: you must confirm within 60s that you still have internet and a desktop.
log INFO "waiting 60s for confirmation; no answer = automatic rollback"
read -r -t 60 -p "Internet and desktop OK? Type 'yes' to keep the firewall: " A || A=""
if [ "$A" = yes ]; then touch "$BACKUP_DIR/.enforced"; log INFO "user confirmed; firewall kept"; else rollback; exit 1; fi
