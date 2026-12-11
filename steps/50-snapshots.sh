#!/bin/bash
# Snapper (snapshots of /, one before and after every apt run) + a disk swapfile.
# Swapfile method: btrfs.readthedocs.io/en/latest/Swapfile.html
source "$(dirname "$0")/lib.sh"
[ "$(findmnt -no FSTYPE /)" = btrfs ] || { warn "/ isn't Btrfs; skipping snapshots and swapfile."; exit 0; }

log "Snapper + Btrfs Assistant"
apt_install snapper btrfs-progs btrfs-assistant
snapper list-configs 2>/dev/null | awk '{print $1}' | grep -qx root || snapper -c root create-config /
snapper -c root set-config TIMELINE_CREATE=yes NUMBER_LIMIT=10 TIMELINE_LIMIT_YEARLY=0 \
  TIMELINE_LIMIT_HOURLY="$SNAPPER_KEEP_HOURLY" TIMELINE_LIMIT_DAILY="$SNAPPER_KEEP_DAILY" \
  TIMELINE_LIMIT_WEEKLY="$SNAPPER_KEEP_WEEKLY" TIMELINE_LIMIT_MONTHLY="$SNAPPER_KEEP_MONTHLY"
systemctl enable --now snapper-timeline.timer snapper-cleanup.timer
# Add my apt hook unless Debian's snapper package ships its own
if dpkg -L snapper | grep -q '/etc/apt/apt.conf.d/'; then
  echo "snapper ships an apt hook; using that."
else
  cat > /etc/apt/apt.conf.d/80snapper-apt <<'HOOK'
// Snapshot before and after every apt run (debian-umbriel). Undo: snapper -c root undochange PRE..POST
DPkg::Pre-Invoke { "if [ -x /usr/bin/snapper ]; then snapper -c root create -t pre -c number -d apt -p > /run/snapper-apt-pre 2>/dev/null || rm -f /run/snapper-apt-pre; fi"; };
DPkg::Post-Invoke { "if [ -s /run/snapper-apt-pre ]; then snapper -c root create -t post --pre-number $(cat /run/snapper-apt-pre) -c number -d apt || true; rm -f /run/snapper-apt-pre; fi"; };
HOOK
fi

log "Swapfile (${SWAPFILE_GB} GiB, own subvolume so snapshots of / still work)"
have=$(awk 'NR>1 && !/zram/ {s+=$3} END {print int(s/1048576)}' /proc/swaps)   # disk swap in GiB
if [ "$SWAPFILE_GB" -eq 0 ] || [ "$have" -ge "$SWAPFILE_GB" ] || [ -e /swap/swapfile ]; then
  echo "Skipped: SWAPFILE_GB=$SWAPFILE_GB, ${have} GiB disk swap already, or /swap/swapfile exists."
else
  btrfs subvolume create /swap
  btrfs filesystem mkswapfile --size "${SWAPFILE_GB}g" /swap/swapfile
  swapon /swap/swapfile
  grep -q '^/swap/swapfile ' /etc/fstab || echo '/swap/swapfile none swap defaults 0 0' >> /etc/fstab
fi
