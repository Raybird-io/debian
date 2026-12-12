#!/bin/bash
# Quick health check after a reboot. Read-only; changes nothing.
ok()   { printf '  \033[32mOK\033[0m   %s\n' "$*"; }
bad()  { printf '  \033[31mFAIL\033[0m %s\n' "$*"; }
info() { printf '  ..   %s\n' "$*"; }
has()  { grep -qw -- "$1" /proc/cmdline; }

echo "Versions"
info "Kernel: $(uname -r)"
info "Mesa:   $(dpkg-query -W -f='${Version}' mesa-vulkan-drivers 2>/dev/null || echo 'not installed')"
info "Umbriel: $(dpkg-query -W -f='${Version}' umbriel 2>/dev/null || echo 'not installed')"
info "Dux Shell: $(dpkg-query -W -f='${Version}' dms 2>/dev/null || echo 'not installed')"

if command -v vulkaninfo >/dev/null; then
  vulkaninfo --summary 2>/dev/null | grep -q 'RADV' && ok "Vulkan: AMD RADV driver" || bad "Vulkan: RADV not found"
fi

echo "Memory"
grep -q '^/dev/zram0' /proc/swaps && ok "zram swap on" || bad "zram swap off"
disk=$(awk 'NR>1 && !/zram/ {s+=$3} END {print int(s/1048576)}' /proc/swaps)
ram=$(awk '/MemTotal/ {print int($2/1048576)}' /proc/meminfo)
[ $((ram + disk)) -ge 46 ] && ok "RAM + disk swap: $((ram + disk)) GiB (Star Citizen wants ~48)" || bad "RAM + disk swap only $((ram + disk)) GiB (Star Citizen wants ~48)"
[ "$(ulimit -Hn)" -ge 524288 ] && ok "Open files limit OK" || bad "Open files hard limit below 524288"
[ "$(cat /proc/sys/vm/max_map_count)" -ge 1048576 ] && ok "vm.max_map_count high enough for games" || bad "vm.max_map_count too low"

echo "Easy Anti-Cheat v2"
mokutil --sb-state 2>/dev/null | grep -q 'SecureBoot enabled' && ok "Secure Boot on" || bad "Secure Boot off (turn on in BIOS)"
[ -e /sys/class/tpm/tpm0 ] && ok "TPM found" || bad "No TPM (turn on fTPM in BIOS)"
grep -q '\[integrity\]' /sys/kernel/security/lockdown 2>/dev/null && ok "Lockdown: integrity" || bad "Lockdown not integrity"
for a in iommu.passthrough=0 sysctl.kernel.kexec_load_disabled=1; do
  has "$a" && ok "Boot option $a" || bad "Boot option $a missing (sudo ./install.sh 40-config)"
done
[ "$(cat /proc/sys/kernel/kexec_load_disabled 2>/dev/null)" = 1 ] && ok "kexec disabled" || bad "kexec not disabled"
grep -qw bpf /sys/kernel/security/lsm 2>/dev/null && ok "BPF LSM active" || bad "BPF LSM not active"
[ -d /sys/class/iommu ] && [ -n "$(ls /sys/class/iommu 2>/dev/null)" ] && ok "IOMMU active" || bad "IOMMU not active (turn on in BIOS)"

echo "Security"
command -v aa-enabled >/dev/null && aa-enabled -q && ok "AppArmor on" || bad "AppArmor off"
systemctl is-active -q ufw && ok "Firewall (ufw) running" || bad "Firewall not running"
[ "$(apt-config dump APT::Periodic::Unattended-Upgrade | grep -o '"1"')" = '"1"' ] && dpkg -s unattended-upgrades >/dev/null 2>&1 && ok "Automatic security updates on" || bad "Automatic security updates off (sudo ./install.sh 70-security)"
[ -e /dev/ntsync ] && ok "NTSYNC available for Proton (/dev/ntsync)" || info "No /dev/ntsync (kernel module missing; Proton uses its older sync method)"

echo "Snapshots"
command -v snapper >/dev/null && snapper list-configs 2>/dev/null | grep -qw root && ok "Snapper config 'root'" || info "No snapper config (fine if / isn't Btrfs)"

echo "Desktop (one tool per job)"
for m in x-scheme-handler/https application/pdf inode/directory; do
  d=$(xdg-mime query default "$m" 2>/dev/null)
  [ -n "$d" ] && ok "Opens $m with $d" || bad "No default app for $m"
done
if [ -n "${WAYLAND_DISPLAY:-}" ]; then
  case ":${XDG_CURRENT_DESKTOP:-}:" in *:umbriel:*|*:Umbriel:*) ok "Desktop name: $XDG_CURRENT_DESKTOP (portals use umbriel-portals.conf)";;
    *) bad "XDG_CURRENT_DESKTOP is '${XDG_CURRENT_DESKTOP:-}', so portals ignore umbriel-portals.conf (sudo ./install.sh 30-login, log in again)";; esac
fi
for p in umbriel gtk gnome-keyring dfiles; do
  compgen -G "/usr/share/xdg-desktop-portal/portals/$p*.portal" >/dev/null && ok "Portal: $p" || bad "Portal missing: $p"
done
[ -e /etc/systemd/user/umbriel-session.target.wants/dms.service ] && ok "Dux Shell starts with Umbriel" || bad "Dux Shell not hooked to umbriel-session.target"
if [ -e /etc/profile.d/zz-umbriel-on-tty1.sh ]; then ok "Login: text login on tty1 starts Umbriel"
elif systemctl is-enabled -q greetd 2>/dev/null; then ok "Login: greetd enabled ($(grep -m1 '^command' /etc/greetd/config.toml 2>/dev/null))"
else bad "No login method set up (sudo ./install.sh 30-login)"; fi
[ -x /usr/local/libexec/kpkg-helper ] && [ -e /usr/share/polkit-1/actions/dev.kriss.kpkg.policy ] && ok "Packages app: helper + polkit rule in place" || bad "Packages app: helper or polkit rule missing (sudo ./install.sh 40-config)"
command -v xwayland-satellite >/dev/null && ok "xwayland-satellite installed (Windows/X11 games)" || bad "xwayland-satellite missing"
dpkg -s qt6-wayland libxcb-cursor0 >/dev/null 2>&1 && ok "Qt Wayland support installed" || bad "qt6-wayland or libxcb-cursor0 missing (Qt apps won't start)"
nmcli -t -f DEVICE,STATE device 2>/dev/null | grep -q ':connected' && ok "NetworkManager manages the network" || bad "NetworkManager isn't managing a connection"
systemctl is-active -q bluetooth && ok "Bluetooth running" || bad "Bluetooth not running"
bluetoothctl list 2>/dev/null | grep -q Controller && ok "Bluetooth adapter found" || bad "No Bluetooth adapter (BIOS, or missing firmware: see README)"
wpctl status >/dev/null 2>&1 && ok "PipeWire audio running" || bad "PipeWire audio not running"
systemctl --user is-enabled -q umbriel-monitors.service 2>/dev/null && ok "umbriel-monitors enabled" || bad "umbriel-monitors not enabled"
[ -d "$HOME/.config/umbriel" ] && info "$HOME/.config/umbriel exists, so Umbriel ignores /etc/xdg/umbriel (see README)"
[ -x /usr/local/bin/umbriel ] && info "Temporary Dux workspace fix: /usr/local/bin/umbriel (delete once Dux sends --index itself)"
