#!/usr/bin/env bash
# READ-ONLY audit. Changes nothing. Logs findings to /var/log/zorin-security/activity.log when run as root.
set -uo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib.sh"
log INFO "=== audit start ==="
log INFO "internet: $(net_ok && echo OK || echo FAIL); desktop: $(desktop_ok && echo OK || echo FAIL)"
log INFO "firewall: $(ufw status 2>/dev/null | head -1 || echo 'ufw not installed')"
log INFO "listening sockets (anything here is reachable from the network):"
ss -tulnH 2>/dev/null | awk '{print "   "$1" "$5}' | while read -r l; do log INFO "$l"; done
for f in /etc/sudoers /etc/sudoers.d/*; do [ -f "$f" ] || continue
  grep -Hn 'NOPASSWD' "$f" 2>/dev/null | while read -r l; do log WARN "passwordless sudo: $l"; done; done
log INFO "members of sudo/admin groups: $(getent group sudo adm 2>/dev/null | tr '\n' ' ')"
awk -F: '$3==0 && $1!="root"{print $1}' /etc/passwd | while read -r u; do log WARN "extra UID-0 account: $u"; done
grep -rl 'Result=yes' /etc/polkit-1/rules.d /etc/polkit-1/localauthority /var/lib/polkit-1 2>/dev/null | while read -r l; do log WARN "polkit auto-allow rule: $l"; done
for s in cups-browsed avahi-daemon ssh smbd nmbd telnet rpcbind; do
  systemctl is-active --quiet "$s" 2>/dev/null && log WARN "service running: $s"; done
log INFO "=== audit end ==="
