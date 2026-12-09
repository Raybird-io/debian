#!/bin/bash
# Disk swapfile on Btrfs, in its own subvolume so it doesn't block Snapper snapshots of /.
# Method from btrfs.readthedocs.io/en/latest/Swapfile.html (mkswapfile, btrfs-progs 6.1+).
set -euo pipefail
source "$(dirname "$0")/lib.sh"

[ "${SWAPFILE_GB:-0}" -gt 0 ] || { echo "SWAPFILE_GB=0, skipping."; exit 0; }

# Disk swap already active (not zram), in GiB
have=$(awk 'NR>1 && !/zram/ {s+=$3} END {print int(s/1048576)}' /proc/swaps)
if [ "$have" -ge "$SWAPFILE_GB" ]; then
  echo "Already ${have} GiB of disk swap."
  exit 0
fi
[ -e /swap/swapfile ] && { echo "/swap/swapfile exists; check it with: swapon --show"; exit 0; }
[ "$(findmnt -no FSTYPE /)" = "btrfs" ] || { warn "/ isn't Btrfs; make a swap partition instead."; exit 0; }

log "Swapfile ${SWAPFILE_GB} GiB"
btrfs subvolume create /swap
btrfs filesystem mkswapfile --size "${SWAPFILE_GB}g" /swap/swapfile
swapon /swap/swapfile
grep -q '^/swap/swapfile ' /etc/fstab || echo '/swap/swapfile none swap defaults 0 0' >> /etc/fstab
