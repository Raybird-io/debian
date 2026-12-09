#!/bin/bash
# Easy Anti-Cheat Linux v2: Epic's Debian kernel options, then a quick check.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "EAC kernel options"
install -D -m 0644 "$REPO_DIR/files/system/etc/default/grub.d/eac.cfg" /etc/default/grub.d/eac.cfg
update-grub

log "Firmware checks (fix these in the BIOS if they fail)"
mokutil --sb-state || warn "Couldn't read Secure Boot state."
if [ -e /sys/class/tpm/tpm0 ]; then echo "TPM: found"; else warn "TPM 2.0 not found. EAC v2 needs it on in the BIOS."; fi
echo "After a reboot, run ./check.sh to confirm the rest."
