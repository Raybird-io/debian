#!/bin/bash
# Remove packages nothing needs any more and clear apt's download cache.
set -euo pipefail
source "$(dirname "$0")/lib.sh"
log "Clean up"
apt-get autoremove --purge -y
apt-get clean
