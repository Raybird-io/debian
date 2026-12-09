#!/bin/bash
# Copy my config files into the system and switch on the services they need.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

log "Copy files/system/ to /"
cp -a --no-preserve=ownership "$REPO_DIR/files/system/." /
# Apply the GNOME Software defaults (usr/share/glib-2.0/schemas/90-debian-umbriel.gschema.override)
glib-compile-schemas /usr/share/glib-2.0/schemas
chmod 0755 /usr/local/libexec/umbriel-monitors /usr/local/libexec/umbriel-resize-on-move
udevadm control --reload-rules || true

log "Default apps: Dux Files for folders, Dux Edit for text"
# Desktop file names come from the installed packages, so nothing is guessed
desktop_of() { dpkg -L "$1" 2>/dev/null | grep -m1 '/applications/.*\.desktop$' | xargs -r basename; }
files_app=$(desktop_of dux-files || true)
edit_app=$(desktop_of dux-edit || true)
[ -n "$files_app" ] && echo "inode/directory=$files_app" >> /etc/xdg/mimeapps.list
[ -n "$edit_app" ] && echo "text/plain=$edit_app" >> /etc/xdg/mimeapps.list
[ -n "$files_app" ] || warn "Dux Files not installed; folder default not set."

systemctl daemon-reload

log "Memory: zram swap and game sysctls"
sysctl --system >/dev/null
systemctl restart systemd-zram-setup@zram0.service || warn "zram starts after the next reboot."

log "User services for Umbriel sessions"
systemctl --global enable umbriel-monitors.service umbriel-resize-on-move.service
# Passwords (replaces oo7 from my Bazzite image). Socket = starts only when an app asks.
if [ -e /usr/lib/systemd/user/gnome-keyring-daemon.socket ]; then
  systemctl --global enable gnome-keyring-daemon.socket
else
  warn "gnome-keyring-daemon.socket not found; the keyring may not start."
fi

log "System services"
systemctl enable podman.socket
systemctl enable NetworkManager.service bluetooth.service
