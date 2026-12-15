#!/usr/bin/env bash
# Shared helpers: activity log + protected-service list. Sourced by the other scripts.
LOG_DIR=/var/log/zorin-security
LOG_FILE=$LOG_DIR/activity.log
BACKUP_DIR=/var/backups/zorin-security
# Services this package must never stop, disable, mask or reconfigure: they keep the
# network up and the Zorin desktop (GNOME/gdm3) alive through boot.
PROTECTED_SERVICES="gdm3 gdm lightdm display-manager NetworkManager systemd-resolved systemd-networkd wpa_supplicant dbus polkit accounts-daemon systemd-logind"

log() { # log LEVEL message...
  local level=$1; shift
  local line; line="$(date -Is) [$level] $*"
  echo "$line"
  if [ "$(id -u)" -eq 0 ]; then
    mkdir -p "$LOG_DIR"; chmod 750 "$LOG_DIR"
    echo "$line" >> "$LOG_FILE"; chmod 640 "$LOG_FILE"
  fi
}

need_root() { [ "$(id -u)" -eq 0 ] || { echo "Run with sudo (needed to read/change firewall)." >&2; exit 1; }; }

# Succeeds when the machine can resolve a name AND reach the internet by IP.
net_ok() {
  ip route show default 2>/dev/null | grep -q . || return 1
  ping -c1 -W3 1.1.1.1 >/dev/null 2>&1 || return 1
  getent hosts example.com >/dev/null 2>&1 || return 1
}

# Succeeds when the graphical session stack is healthy (or this is not a desktop).
desktop_ok() {
  command -v systemctl >/dev/null || return 0
  local dm; dm=$(systemctl is-active display-manager 2>/dev/null)
  [ "$dm" = active ] || [ "$dm" = "" ] || return 1
  [ "$(systemctl get-default 2>/dev/null)" = graphical.target ] || return 1
}
