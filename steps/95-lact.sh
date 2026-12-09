#!/bin/bash
# LACT (AMD GPU overclock/undervolt/fans) from its official GitHub release, checked by sha256.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

if dpkg-query -W -f='${Version}' lact 2>/dev/null | grep -q "^$LACT_VERSION"; then
  echo "LACT $LACT_VERSION already installed."
else
  log "LACT $LACT_VERSION"
  file="lact-$LACT_VERSION-0.amd64.debian-13.deb"
  tmp=$(mktemp -d)
  curl -fsSL -o "$tmp/$file" "https://github.com/ilya-zlobintsev/LACT/releases/download/v$LACT_VERSION/$file"
  echo "$LACT_SHA256  $tmp/$file" | sha256sum -c - || die "LACT download doesn't match LACT_SHA256."
  apt_install "$tmp/$file"
  rm -rf "$tmp"
fi
systemctl enable --now lactd.service
