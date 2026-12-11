#!/bin/bash
# How you log in (LOGIN in config.env):
#   dux-greeter  Dux's login screen on greetd. Default. niri only draws the login screen
#                (Dux doesn't support Umbriel for that); after login you get Umbriel + Dux.
#   tty          Text login on tty1 that starts Umbriel + Dux. The backup.
source "$(dirname "$0")/lib.sh"
PROFILE=/etc/profile.d/zz-umbriel-on-tty1.sh

if [ "$LOGIN" = dux-greeter ]; then
  log "Dux Greeter"
  apt_install greetd dux-greeter niri
  usermod -aG video,render,input greeter   # greeter user: GPU and input devices
  rm -f "$PROFILE"
  systemctl enable greetd
  echo "First time only, as your user, one per line: dms-greeter install / dms-greeter sync / dms-greeter status"
  exit 0
fi

log "Text login on tty1 that starts Umbriel"
# Read the start command and desktop name from Umbriel's own session file
session=$(ls /usr/share/wayland-sessions/*umbriel*.desktop 2>/dev/null | head -n1)
[ -n "$session" ] || die "No Umbriel session file in /usr/share/wayland-sessions/."
cmd=$(grep -m1 '^Exec=' "$session" | cut -d= -f2-)
desk=$(grep -m1 '^DesktopNames=' "$session" | cut -d= -f2- | tr ';' ':' | sed 's/:$//')
# A login screen sets XDG_CURRENT_DESKTOP; a text login doesn't, but portals need it
# (it's how they pick umbriel-portals.conf, i.e. Dux Files as the file picker).
cat > "$PROFILE" <<PROF
# Added by debian-umbriel (steps/30-login.sh). Other TTYs (Ctrl+Alt+F3) stay text for rescue.
if [ -z "\${WAYLAND_DISPLAY:-}" ] && [ "\$(tty)" = /dev/tty1 ]; then
  export XDG_CURRENT_DESKTOP=${desk:-umbriel} XDG_SESSION_TYPE=wayland
  systemctl --user import-environment XDG_CURRENT_DESKTOP XDG_SESSION_TYPE 2>/dev/null
  exec $cmd
fi
PROF
systemctl disable greetd 2>/dev/null || true
systemctl unmask getty@tty1 2>/dev/null || true
