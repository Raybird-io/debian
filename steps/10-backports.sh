#!/bin/bash
# Newer kernel, AMD firmware and Mesa from trixie-backports (RX 9070 XT / RDNA4).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Kernel, firmware and Mesa from trixie-backports"
mapfile -t PKGS < <(read_list "$REPO_DIR/packages/backports.txt")
check_pkgs "${PKGS[@]}"
apt_install -t trixie-backports "${PKGS[@]}"

# The new kernel only runs after a reboot
log "Installed kernels:"
dpkg-query -W -f='${Package} ${Version}\n' 'linux-image-[0-9]*' | sort
