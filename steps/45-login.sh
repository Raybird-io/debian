#!/bin/bash
# How you log in. Set LOGIN in config.env:
#   tty         = log in on the text screen (tty1); Umbriel + Dux start straight away. Default.
#   dux-greeter = Dux's graphical login screen (greetd, drawn by niri). Didn't start on my PC yet.
set -euo pipefail
source "$(dirname "$0")/lib.sh"

PROFILE=/etc/profile.d/zz-umbriel-on-tty1.sh

if [ "$LOGIN" = dux-greeter ]; then
  log "Dux Greeter"
  check_pkgs greetd dux-greeter niri
  apt_install greetd dux-greeter niri
  # The greeter runs as user 'greeter' and needs the GPU and input devices
  id greeter >/dev/null 2>&1 && usermod -aG video,render,input greeter
  rm -f "$PROFILE"
  echo "Now run once as your user: dms-greeter install --yes && dms greeter sync"
  exit 0
fi

log "Text login on tty1 that starts Umbriel"
# Take the start command from Umbriel's own login entry, so it always matches the package
cmd=$(grep -h -m1 '^Exec=' /usr/share/wayland-sessions/*umbriel*.desktop 2>/dev/null | head -n1 | cut -d= -f2-)
[ -n "$cmd" ] || die "No Umbriel entry in /usr/share/wayland-sessions/; can't tell how to start it."
cat > "$PROFILE" <<PROF
# Added by debian-umbriel (steps/45-login.sh): after logging in on tty1, start Umbriel.
# Other TTYs (Ctrl+Alt+F3...) stay plain text for rescue.
if [ -z "\${WAYLAND_DISPLAY:-}" ] && [ "\$(tty)" = /dev/tty1 ]; then
  exec $cmd
fi
PROF
chmod 0644 "$PROFILE"
# No graphical login screen in this mode
if systemctl is-enabled -q greetd 2>/dev/null; then
  systemctl disable greetd
fi
systemctl unmask getty@tty1 >/dev/null 2>&1 || true
echo "Umbriel start command: $cmd"
