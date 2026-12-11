#!/bin/bash
# Shared helpers for the step scripts. Sourced, not run.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FILES="$REPO_DIR/files/system"
# shellcheck source=../config.env
source "$REPO_DIR/config.env"
export DEBIAN_FRONTEND=noninteractive

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31mxx  %s\033[0m\n' "$*" >&2; exit 1; }

# Install packages. Stops first if a name doesn't exist (typos, renamed packages).
#   apt_install [-t trixie-backports] pkg...
apt_install() {
  local opts=() p
  [ "${1:-}" = -t ] && { opts=(-t "$2"); shift 2; }
  for p in "$@"; do apt-cache show "$p" >/dev/null 2>&1 || die "Not found in apt: $p"; done
  apt-get install -y "${opts[@]}" "$@"
}

# Package names from a list in packages/ (comments and blank lines removed)
list() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$REPO_DIR/packages/$1"; }

# Add an apt repo key (ASCII-armored URL) as /etc/apt/keyrings/<name>.gpg
add_key() {
  install -d -m 0755 /etc/apt/keyrings
  curl -fsSL "$1" | gpg --dearmor --yes -o "/etc/apt/keyrings/$2.gpg"
  chmod 0644 "/etc/apt/keyrings/$2.gpg"
}
