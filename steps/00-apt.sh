#!/bin/bash
# Apt sources (main + contrib/non-free + backports), 32-bit, base packages.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Apt sources"
# The installer may have written the old one-line format. Keep a backup, use deb822 files instead.
[ -f /etc/apt/sources.list ] && [ -s /etc/apt/sources.list ] && mv /etc/apt/sources.list /etc/apt/sources.list.bak
install -m 0644 "$REPO_DIR"/files/system/etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/
# Recommended packages ARE installed (full, integrated desktop). Older versions of this repo turned them off.
rm -f /etc/apt/apt.conf.d/99-no-recommends
# ...but no other login screen or shell may come in with them
install -m 0644 "$REPO_DIR"/files/system/etc/apt/preferences.d/no-other-login /etc/apt/preferences.d/

log "32-bit packages for Steam/Proton"
dpkg --print-foreign-architectures | grep -qx i386 || dpkg --add-architecture i386

apt-get update
apt-get full-upgrade -y

log "Base packages"
mapfile -t PKGS < <(read_list "$REPO_DIR/packages/base.txt")
check_pkgs "${PKGS[@]}"
apt_install "${PKGS[@]}"

log "Let NetworkManager run the network (the shell's network menu needs it)"
# The Debian installer puts your network card in /etc/network/interfaces, and NetworkManager
# ignores anything listed there (NetworkManager.conf, [ifupdown] managed=false).
# Keep only loopback there; the connection stays up now and NetworkManager takes over on reboot.
if awk '$1 ~ /^(auto|allow-hotplug|iface)$/ && $2 != "lo" {f=1} END {exit !f}' /etc/network/interfaces 2>/dev/null; then
  [ -e /etc/network/interfaces.bak ] || cp /etc/network/interfaces /etc/network/interfaces.bak
  printf 'auto lo\niface lo inet loopback\n\nsource /etc/network/interfaces.d/*\n' > /etc/network/interfaces
fi
