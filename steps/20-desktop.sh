#!/bin/bash
# Umbriel (compositor, by noctalia.dev) + Dux Shell and apps (by Dux Labs).
# Sources: docs.noctalia.dev/umbriel/installation (Debian Trixie), duxlabs.dev/docs/repo/#debian
source "$(dirname "$0")/lib.sh"
OBS="https://download.opensuse.org/repositories"

log "Repos: Umbriel (pkg.noctalia.dev) and Dux Labs (OBS)"
if ! dpkg -s nickh-archive-keyring >/dev/null 2>&1; then
  curl -fsSL -o /tmp/nickh-archive-keyring.deb https://pkg.noctalia.dev/deb/nickh-archive-keyring.deb
  dpkg -i /tmp/nickh-archive-keyring.deb && rm -f /tmp/nickh-archive-keyring.deb
fi
curl -fsSL -o /etc/apt/sources.list.d/noctalia-trixie.sources https://pkg.noctalia.dev/deb/noctalia-trixie.sources
for repo in dms dux-repo; do
  add_key "$OBS/home:duxlabs-dev:$repo/Debian_13/Release.key" "home-duxlabs-dev-$repo"
  echo "deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-$repo.gpg] $OBS/home:/duxlabs-dev:/$repo/Debian_13/ /" \
    > "/etc/apt/sources.list.d/home-duxlabs-dev-$repo.list"
done
apt-get update

log "Umbriel + its portal, and quickshell (all from trixie-backports, as both docs say)"
apt_install -t trixie-backports umbriel xdg-desktop-portal-umbriel quickshell

log "Dux Shell and apps (packages/dux.txt)"
mapfile -t PKGS < <(list dux.txt)
apt_install "${PKGS[@]}"

log "Start Dux Shell with Umbriel sessions"
[ -e /usr/lib/systemd/user/umbriel-session.target ] || warn "umbriel-session.target not found."
systemctl --global add-wants umbriel-session.target dms.service
