#!/bin/bash
set -euo pipefail
source "$(dirname "$0")/lib.sh"
log "Clean up"
apt-get autoremove --purge -y
apt-get clean
