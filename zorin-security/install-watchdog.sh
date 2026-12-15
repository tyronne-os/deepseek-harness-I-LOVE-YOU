#!/usr/bin/env bash
# Installs an hourly audit timer. Adds two unit files only; touches no existing service.
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib.sh"; need_root
cat > /etc/systemd/system/zorin-security-watchdog.service <<U
[Unit]
Description=Zorin security audit and firewall watchdog
[Service]
Type=oneshot
ExecStart=$HERE/watchdog.sh
U
cat > /etc/systemd/system/zorin-security-watchdog.timer <<U
[Unit]
Description=Hourly Zorin security audit
[Timer]
OnBootSec=5min
OnUnitActiveSec=1h
[Install]
WantedBy=timers.target
U
systemctl daemon-reload && systemctl enable --now zorin-security-watchdog.timer
log INFO "watchdog timer installed"
