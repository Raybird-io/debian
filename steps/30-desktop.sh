#!/bin/bash
# Umbriel (compositor), Noctalia (shell) and Noctalia Greeter (login screen), all by noctalia.dev,
# from the NickH apt repo. Sources:
#   https://docs.noctalia.dev/umbriel/installation/
#   https://docs.noctalia.dev/noctalia/getting-started/installation/
#   https://docs.noctalia.dev/greeter/installation/
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Noctalia apt repo"
if ! dpkg -s nickh-archive-keyring >/dev/null 2>&1; then
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/nickh-archive-keyring.deb" https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
  dpkg -i "$tmp/nickh-archive-keyring.deb"
  rm -rf "$tmp"
fi
curl -fsSL -o /etc/apt/sources.list.d/noctalia-trixie.sources \
  https://pkg.noctalia.dev/deb/noctalia-trixie.sources
apt-get update

log "Umbriel + its screen-sharing portal (Trixie: -t trixie-backports, per Noctalia's docs)"
apt_install -t trixie-backports umbriel xdg-desktop-portal-umbriel

log "Noctalia shell"
apt_install noctalia

log "Noctalia Greeter (its Debian package sets up greetd)"
apt_install -t trixie-backports noctalia-greeter
systemctl enable greetd.service

# Windows games run through xwayland-satellite. Install it if umbriel didn't pull it in.
if ! command -v xwayland-satellite >/dev/null; then
  if apt-cache show xwayland-satellite >/dev/null 2>&1; then
    apt_install -t trixie-backports xwayland-satellite
  else
    warn "xwayland-satellite not found in apt: X11/Windows games won't open."
  fi
fi

# Things my setup expects. Just check.
[ -e /usr/lib/systemd/user/umbriel-session.target ] \
  || warn "umbriel-session.target not found. My helper scripts hook into it."
grep -q noctalia-greeter-session /etc/greetd/config.toml 2>/dev/null \
  || warn "greetd isn't set to Noctalia Greeter yet. See README, 'Login screen'."
