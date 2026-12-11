#!/bin/bash
# Steam (Debian), Flatpak apps (Flathub), LACT (GPU tuning, official GitHub .deb).
source "$(dirname "$0")/lib.sh"

log "Steam (asks you to accept Valve's licence the first time)"
DEBIAN_FRONTEND=readline apt_install steam-installer steam-devices

log "Flathub + apps (packages/flatpaks.txt). Commands from flathub.org/setup/Debian"
apt_install flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
mapfile -t APPS < <(list flatpaks.txt)
flatpak install -y --noninteractive --system flathub "${APPS[@]}"

log "LACT $LACT_VERSION (checked against LACT_SHA256)"
if ! dpkg-query -W -f='${Version}' lact 2>/dev/null | grep -q "^$LACT_VERSION"; then
  deb="/tmp/lact-$LACT_VERSION-0.amd64.debian-13.deb"
  curl -fsSL -o "$deb" "https://github.com/ilya-zlobintsev/LACT/releases/download/v$LACT_VERSION/${deb#/tmp/}"
  echo "$LACT_SHA256  $deb" | sha256sum -c - || die "LACT download doesn't match LACT_SHA256."
  apt-get install -y "$deb" && rm -f "$deb"
fi
systemctl enable --now lactd.service
