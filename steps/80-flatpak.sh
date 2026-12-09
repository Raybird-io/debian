#!/bin/bash
# Flatpak + Flathub (commands from flathub.org/setup/Debian), then my apps.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Flatpak and Flathub"
apt_install flatpak
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

log "Flatpak apps"
mapfile -t APPS < <(read_list "$REPO_DIR/packages/flatpaks.txt")
[ ${#APPS[@]} -eq 0 ] || flatpak install -y --noninteractive --system flathub "${APPS[@]}"
