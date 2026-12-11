#!/bin/bash
# Debian sources, 32-bit, base packages, newer kernel + Mesa from backports, NetworkManager.
source "$(dirname "$0")/lib.sh"

log "Apt settings: sources (main contrib non-free non-free-firmware + backports), pins, auto security updates"
# The installer may have written the old one-line format. Keep a backup, use deb822 files instead.
[ -s /etc/apt/sources.list ] && mv /etc/apt/sources.list /etc/apt/sources.list.bak
rm -f /etc/apt/apt.conf.d/99-no-recommends   # older versions of this repo turned recommends off
cp -r "$FILES/etc/apt/." /etc/apt/
dpkg --print-foreign-architectures | grep -qx i386 || dpkg --add-architecture i386   # Steam/Proton
apt-get update
apt-get full-upgrade -y

log "Base packages (packages/base.txt)"
mapfile -t PKGS < <(list base.txt)
apt_install "${PKGS[@]}"

log "Kernel, AMD firmware and Mesa from trixie-backports (packages/backports.txt)"
mapfile -t PKGS < <(list backports.txt)
apt_install -t trixie-backports "${PKGS[@]}"

log "Let NetworkManager run the network"
# The Debian installer lists your network card in /etc/network/interfaces, and NetworkManager
# ignores anything listed there. Keep only loopback; NetworkManager takes over on reboot.
if awk '$1 ~ /^(auto|allow-hotplug|iface)$/ && $2 != "lo" {f=1} END {exit !f}' /etc/network/interfaces 2>/dev/null; then
  [ -e /etc/network/interfaces.bak ] || cp /etc/network/interfaces /etc/network/interfaces.bak
  printf 'auto lo\niface lo inet loopback\n\nsource /etc/network/interfaces.d/*\n' > /etc/network/interfaces
fi
systemctl enable NetworkManager.service bluetooth.service podman.socket
