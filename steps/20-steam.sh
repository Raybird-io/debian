#!/bin/bash
# Steam from Debian (contrib). Asks you to accept Valve's licence once.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Steam"
if dpkg -s steam-installer >/dev/null 2>&1; then
  echo "Already installed."
  exit 0
fi
check_pkgs steam-installer steam-devices
# Run with prompts on, so you can read and accept the Steam licence yourself.
# --install-recommends: Debian's steam-libs lists many runtime libraries (64 + 32-bit)
# as Recommends; kept explicit so Steam gets them whatever apt's default is.
DEBIAN_FRONTEND=readline apt-get install -y --install-recommends steam-installer steam-devices
