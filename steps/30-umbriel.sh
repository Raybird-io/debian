#!/bin/bash
# Umbriel compositor (standalone, by noctalia.dev) from the NickH apt repo.
# Source: https://docs.noctalia.dev/umbriel/installation/ (Debian Trixie section)
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Umbriel repo"
if ! dpkg -s nickh-archive-keyring >/dev/null 2>&1; then
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/nickh-archive-keyring.deb" https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
  dpkg -i "$tmp/nickh-archive-keyring.deb"
  rm -rf "$tmp"
fi
curl -fsSL -o /etc/apt/sources.list.d/noctalia-trixie.sources \
  https://pkg.noctalia.dev/deb/noctalia-trixie.sources
apt-get update

log "Umbriel (Trixie needs -t trixie-backports, per Noctalia's docs)"
apt_install -t trixie-backports umbriel

# Things my setup expects. Noctalia's Debian docs don't list them, so just check.
[ -e /usr/lib/systemd/user/umbriel-session.target ] \
  || warn "umbriel-session.target not found. Dux and my helper scripts hook into it."
compgen -G "/usr/share/wayland-sessions/*umbriel*" >/dev/null \
  || warn "No Umbriel login-screen entry in /usr/share/wayland-sessions/."
compgen -G "/usr/share/xdg-desktop-portal/portals/umbriel*.portal" >/dev/null \
  || warn "No Umbriel portal found: screen sharing won't work until one is installed."
