#!/bin/bash
# For systems installed with an older version of this repo (recommends were off):
# installs the recommended packages of everything already installed.
#   ./tools/add-missing-recommends.sh         show what would be installed (changes nothing)
#   ./tools/add-missing-recommends.sh --yes   install it (asks for sudo)
# Your "manually installed" marks are kept, so 'apt autoremove' still works as before.
set -euo pipefail
[ -e /etc/apt/apt.conf.d/99-no-recommends ] && { echo "Run 'sudo ./install.sh 10-system' first."; exit 1; }
[ -e /etc/apt/preferences.d/no-other-login ] || { echo "Run 'sudo ./install.sh 10-system' first."; exit 1; }

mapfile -t ALL < <(dpkg-query -W -f='${db:Status-Abbrev} ${binary:Package}\n' | awk '$1=="ii"{print $2}')

if [ "${1:-}" != --yes ]; then
  apt-get install --simulate --install-recommends "${ALL[@]}" 2>/dev/null | grep -E '^(Inst|Remv) ' || echo "Nothing missing."
  echo; echo "Nothing was changed. 'Remv' lines would be removals: don't continue if you see any."
  exit 0
fi

manual=$(mktemp); apt-mark showmanual > "$manual"
sudo apt-get install --install-recommends "${ALL[@]}"
# apt marks every named package as manual; put the old marks back
sudo apt-mark auto "${ALL[@]}" >/dev/null
xargs -a "$manual" sudo apt-mark manual >/dev/null
rm -f "$manual"
