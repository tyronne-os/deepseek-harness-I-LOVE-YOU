# Zorin security team (firewall, audit, watchdog)

Run these ON YOUR ZORIN MACHINE. Copy this folder over, then:

    sudo ./audit.sh                                   # 1. read-only look, changes nothing
    sudo ./harden-firewall.sh                         # 2. dry run: prints the plan
    sudo ./harden-firewall.sh --apply --disable-cups-browsed
    sudo ./install-watchdog.sh                        # 3. hourly audit + firewall repair

Add `--allow-from 192.168.1.0/24` only if you need your own LAN devices to reach this machine. Default: nobody.

## Roles
| Role | Script | Does |
|---|---|---|
| Firewall | `harden-firewall.sh` | Default-deny inbound, outbound open, exploited ports denied by name, IPv6 on |
| Auditor | `audit.sh` | Read-only: open ports, passwordless sudo, extra root accounts, polkit auto-allow rules, risky services |
| Watchdog | `watchdog.sh` + timer | Hourly audit; re-enables the firewall only if something switched it off |

## Never-lose-connection / never-black-screen rules
- Refuses to start unless internet and the display manager are healthy first.
- After enabling, re-checks internet and desktop; any failure rolls back at once.
- You must type `yes` within 60 s; no answer rolls back by itself.
- Outbound is never blocked, and `lib.sh` lists services this package must never touch (gdm3, NetworkManager, systemd-resolved, wpa_supplicant, dbus, polkit, logind, ...). It never edits GRUB, initramfs, kernel or graphics drivers.
- Backups of `/etc/ufw` go to `/var/backups/zorin-security/`.

## Activity record
Everything is appended to `/var/log/zorin-security/activity.log` (root only). Read it with `sudo less /var/log/zorin-security/activity.log`.

## What this cannot do
A firewall blocks network connections. It does not stop a local program from posing as you or using sudo. The audit reports passwordless sudo and polkit auto-allow rules; removing them is a manual decision (edit with `sudo visudo`). Mark such findings as yours to fix.
