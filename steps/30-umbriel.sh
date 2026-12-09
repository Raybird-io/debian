#!/bin/bash
# Umbriel compositor (standalone, by noctalia.dev) + its screen-sharing portal, from the NickH apt repo.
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

log "Umbriel + screen-sharing portal (Trixie: -t trixie-backports, per Noctalia's docs)"
apt_install -t trixie-backports umbriel xdg-desktop-portal-umbriel

[ -e /usr/lib/systemd/user/umbriel-session.target ] \
  || warn "umbriel-session.target not found. Dux and my helper scripts hook into it."
