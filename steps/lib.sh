#!/bin/bash
# Shared helpers for the step scripts. Sourced, not run.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=../config.env
source "$REPO_DIR/config.env"

export DEBIAN_FRONTEND=noninteractive

log()  { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[1;31mxx  %s\033[0m\n' "$*" >&2; exit 1; }

# Print a package list without comments or blank lines
read_list() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1"; }

# Stop early if any package name doesn't exist (catches typos and renamed packages)
check_pkgs() {
  local missing=() p
  for p in "$@"; do
    apt-cache show "$p" >/dev/null 2>&1 || missing+=("$p")
  done
  [ ${#missing[@]} -eq 0 ] || die "Not found in apt: ${missing[*]}"
}

apt_install() { apt-get install -y "$@"; }

# Add an apt repo key (ASCII-armored URL) to /etc/apt/keyrings/<name>.gpg
add_key() {
  local url="$1" name="$2"
  install -d -m 0755 /etc/apt/keyrings
  curl -fsSL "$url" | gpg --dearmor --yes -o "/etc/apt/keyrings/$name.gpg"
  chmod 0644 "/etc/apt/keyrings/$name.gpg"
}
