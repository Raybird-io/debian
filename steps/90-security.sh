#!/bin/bash
# Firewall (ufw: block incoming, allow outgoing) and AppArmor (on by default in Debian).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Firewall"
apt_install ufw
ufw default deny incoming
ufw default allow outgoing
ufw --force enable

log "AppArmor"
apt_install apparmor apparmor-utils
systemctl enable apparmor.service
aa-enabled && echo "AppArmor: on" || warn "AppArmor isn't active yet (reboot, then run ./check.sh)."
