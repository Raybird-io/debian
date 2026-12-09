#!/bin/bash
# Snapper snapshots of / on Btrfs, plus a snapshot before and after every apt run.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

[ "$(findmnt -no FSTYPE /)" = "btrfs" ] || { warn "/ isn't Btrfs; skipping snapshots."; exit 0; }

log "Snapper"
check_pkgs snapper btrfs-progs btrfs-assistant
apt_install snapper btrfs-progs btrfs-assistant   # btrfs-assistant = visual Snapper tool

if ! snapper list-configs 2>/dev/null | awk '{print $1}' | grep -qx root; then
  snapper -c root create-config /
fi
snapper -c root set-config \
  TIMELINE_CREATE=yes \
  TIMELINE_LIMIT_HOURLY="$SNAPPER_KEEP_HOURLY" \
  TIMELINE_LIMIT_DAILY="$SNAPPER_KEEP_DAILY" \
  TIMELINE_LIMIT_WEEKLY="$SNAPPER_KEEP_WEEKLY" \
  TIMELINE_LIMIT_MONTHLY="$SNAPPER_KEEP_MONTHLY" \
  TIMELINE_LIMIT_YEARLY=0 \
  NUMBER_LIMIT=10
systemctl enable --now snapper-timeline.timer snapper-cleanup.timer

log "Apt snapshots"
# Only add mine if Debian's snapper package doesn't already ship an apt hook
if grep -lqs snapper /etc/apt/apt.conf.d/* && [ ! -e /etc/apt/apt.conf.d/80snapper-apt ]; then
  echo "An apt hook for snapper already exists; not adding another."
else
  cat > /etc/apt/apt.conf.d/80snapper-apt <<'HOOK'
// Snapshot before and after every apt/dpkg run (added by debian-umbriel).
// Undo an update: snapper -c root list, then: sudo snapper -c root undochange PRE..POST
DPkg::Pre-Invoke { "if [ -x /usr/bin/snapper ]; then snapper -c root create -t pre -c number -d apt -p > /run/snapper-apt-pre 2>/dev/null || rm -f /run/snapper-apt-pre; fi"; };
DPkg::Post-Invoke { "if [ -s /run/snapper-apt-pre ]; then snapper -c root create -t post --pre-number $(cat /run/snapper-apt-pre) -c number -d apt || true; rm -f /run/snapper-apt-pre; fi"; };
HOOK
fi

