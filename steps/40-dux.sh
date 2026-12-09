#!/bin/bash
# Dux Modular Shell (DMS) + Dux apps from Dux Labs' OBS repos.
# Sources: https://duxlabs.dev/docs/dms/installation  and  https://duxlabs.dev/docs/repo/#debian
set -euo pipefail
source "$(dirname "$0")/lib.sh"

OBS="https://download.opensuse.org/repositories"

log "Quickshell from trixie-backports (Dux docs: use Debian's, not the deprecated OBS one)"
apt_install -t trixie-backports quickshell

log "Dux repos"
install -m 0644 "$REPO_DIR/files/system/etc/apt/preferences.d/dux-no-obs-quickshell" /etc/apt/preferences.d/
for repo in dms dux-repo; do
  add_key "$OBS/home:duxlabs-dev:$repo/Debian_13/Release.key" "home-duxlabs-dev-$repo"
  echo "deb [signed-by=/etc/apt/keyrings/home-duxlabs-dev-$repo.gpg] $OBS/home:/duxlabs-dev:/$repo/Debian_13/ /" \
    > "/etc/apt/sources.list.d/home-duxlabs-dev-$repo.list"
done
apt-get update

log "Dux Shell and apps"
mapfile -t PKGS < <(read_list "$REPO_DIR/packages/dux.txt")
check_pkgs "${PKGS[@]}"
apt_install "${PKGS[@]}"

log "Start Dux Shell in Umbriel sessions only"
if [ -e /usr/lib/systemd/user/dms.service ]; then
  systemctl --global add-wants umbriel-session.target dms.service
else
  warn "dms.service not found. Run 'dms systemd enable' as your user after first login."
fi
