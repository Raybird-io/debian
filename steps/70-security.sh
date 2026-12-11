#!/bin/bash
# Firewall (ufw: block incoming), AppArmor, automatic Debian security updates.
source "$(dirname "$0")/lib.sh"

log "Firewall"
apt_install ufw
ufw default deny incoming
ufw default allow outgoing
ufw --force enable
# Steam Remote Play, home network only (STEAM_REMOTE_PLAY in config.env).
# Ports from Valve's "Required Ports for Steam": UDP 27031-27036, TCP 27036-27037.
action=allow; [ "$STEAM_REMOTE_PLAY" = yes ] || action="delete allow"
for net in 192.168.0.0/16 10.0.0.0/8 172.16.0.0/12; do
  ufw $action from "$net" to any port 27031:27036 proto udp >/dev/null 2>&1 || true
  ufw $action from "$net" to any port 27036:27037 proto tcp >/dev/null 2>&1 || true
done

log "AppArmor (on by default in Debian)"
apt_install apparmor apparmor-utils
systemctl enable apparmor.service

log "Automatic security updates (settings: files/system/etc/apt/apt.conf.d/52debian-umbriel-unattended)"
apt_install unattended-upgrades
systemctl enable apt-daily.timer apt-daily-upgrade.timer
