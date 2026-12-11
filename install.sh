#!/bin/bash
# ── debian-umbriel: set up Debian 13 like my Bazzite image ──
# Safe to run again: each step skips or redoes work without breaking things.
#
#   sudo ./install.sh              run every step in order
#   sudo ./install.sh 20-desktop      run one step (name from steps/, without .sh)
set -euo pipefail
cd "$(dirname "$0")"

[ "$(id -u)" = 0 ] || { echo "Run with sudo: sudo ./install.sh"; exit 1; }
. /etc/os-release
[ "${VERSION_CODENAME:-}" = trixie ] || { echo "This is for Debian 13 (trixie). Found: ${PRETTY_NAME:-unknown}"; exit 1; }
[ "$(dpkg --print-architecture)" = amd64 ] || { echo "amd64 only."; exit 1; }

LOG=/var/log/debian-umbriel-install.log
exec > >(tee -a "$LOG") 2>&1
echo "── $(date -Is) install.sh $* ──"

if [ $# -gt 0 ]; then
  STEPS=()
  for s in "$@"; do STEPS+=("steps/${s%.sh}.sh"); done
else
  STEPS=(steps/[0-9][0-9]-*.sh)
fi

for step in "${STEPS[@]}"; do
  [ -f "$step" ] || { echo "No such step: $step"; exit 1; }
  bash "$step"
done

cat <<'DONE'

All done. Next:
  1. Reboot.
  2. Run ./check.sh (no sudo) to confirm kernel, Mesa and EAC settings.
  3. First time with the Dux Greeter: see README, "Dux Greeter".
Log: /var/log/debian-umbriel-install.log
DONE
