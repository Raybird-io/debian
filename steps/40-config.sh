#!/bin/bash
# Copy files/system/ to / (configs, zram, game sysctls, EAC boot options...) and switch on services.
source "$(dirname "$0")/lib.sh"

log "Copy files/system/ to /"
cp -a --no-preserve=ownership "$FILES/." /
chmod 0755 /usr/local/libexec/umbriel-monitors /usr/local/libexec/umbriel-resize-on-move /usr/local/bin/umbriel \
  /usr/local/bin/kpkg /usr/local/libexec/kpkg-helper

log "Default apps: Dux Files for folders, Dux Edit for text (names read from the packages)"
desktop_of() { dpkg -L "$1" 2>/dev/null | grep -m1 '/applications/.*\.desktop$' | xargs -r basename; }
for pair in inode/directory:dux-files text/plain:dux-edit; do
  app=$(desktop_of "${pair#*:}" || true)
  [ -n "$app" ] && echo "${pair%%:*}=$app" >> /etc/xdg/mimeapps.list || warn "${pair#*:} not installed."
done

log "Apply: GNOME Software defaults, udev, sysctl, zram, EAC boot options"
glib-compile-schemas /usr/share/glib-2.0/schemas
udevadm control --reload-rules || true
systemctl daemon-reload
sysctl --system >/dev/null
systemctl restart systemd-zram-setup@zram0.service || warn "zram starts after the next reboot."
update-grub

log "Services in every Umbriel session"
systemctl --global enable umbriel-monitors.service umbriel-resize-on-move.service gnome-keyring-daemon.socket
