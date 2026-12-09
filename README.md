# debian-umbriel

My Bazzite setup, rebuilt on **Debian 13 (Trixie)**: Umbriel + Dux Shell, a newer kernel and Mesa from backports, Steam, Flatpak, EAC v2 boot options, snapshots, firewall.

It's a recipe, not an image: install plain Debian, then run `install.sh`. Running it again is safe.

> **Status: untested.** Written from official docs, never run on real hardware yet. Try it on a spare drive first.

---

## Before you start (BIOS)

- **Secure Boot:** on
- **TPM 2.0 (fTPM):** on
- **IOMMU:** on

All three are needed for Easy Anti-Cheat v2.

## 0. Put this on GitHub (once)

```bash
cd debian-umbriel
git init && git add -A && git commit -m "First version"
git remote add origin git@github.com:<you>/debian-umbriel.git
git push -u origin main
```

## 1. Install Debian

1. Download the Debian 13 **netinst** ISO from debian.org and boot it.
2. **Unplug your Bazzite and Windows drives** while installing, so Debian puts GRUB on the new drive only. (My advice, not from Debian's docs.)
3. Users: **leave the root password empty**, so your user gets `sudo`.
4. Partitioning: pick **Manual**, make an EFI partition, and make `/` **btrfs**. A separate `/home` partition keeps your files out of system snapshots.
5. Software selection: **untick every desktop**. Keep "standard system utilities".
6. Finish, plug the other drives back in, boot Debian.

## 2. Run the recipe

```bash
sudo apt install git
git clone https://github.com/<you>/debian-umbriel.git
cd debian-umbriel
sudo ./install.sh
```

Steam asks you to accept its licence once. Then reboot.

## 3. First boot

```bash
./check.sh                       # everything should say OK
dms-greeter install --yes        # Dux login screen
dms greeter sync                 # copy your Dux theme to it
```

Reboot and pick **Umbriel** at the login screen.

If `~/.config/umbriel/` exists, Umbriel ignores the config in `/etc/xdg/umbriel/`. Move it: `mv ~/.config/umbriel ~/.config/umbriel.old`.

---

## Who does what

One tool per job, so nothing fights over the same thing.

| Job | Tool |
| --- | --- |
| Windows, workspaces | Umbriel |
| Bar, launcher, notifications, lock screen, password pop-ups (polkit) | Dux Shell |
| Login screen | Dux Greeter (on greetd, drawn with niri) |
| Screen sharing, open/save dialogs | Portals: Umbriel, Dux Files, GTK as fallback |
| Saved passwords | GNOME Keyring |
| Network / Bluetooth / sound | NetworkManager / BlueZ / PipeWire |
| App installs and updates | GNOME Software (apt + Flatpak + firmware), or `apt` in a terminal |
| Snapshots | Snapper |

Don't add a second one of these (for example mako or a polkit agent), or they'll clash.

---

## Day to day

| Task | Command |
| --- | --- |
| Update everything | `sudo apt update && sudo apt full-upgrade && flatpak update` (or GNOME Software) |
| Apply repo changes | `git pull && sudo ./install.sh` |
| Run one step | `sudo ./install.sh 40-dux` |
| List snapshots | `sudo snapper -c root list` |
| Add an AppImage | Open it with Gear Lever |
| App only on another distro | Make a container in DistroShelf (distrobox) |
| Undo an apt run | `sudo snapper -c root undochange PRE..POST` (numbers from the list) |

Backported packages (kernel, Mesa, firmware) keep updating from backports on their own.

## What each step does

| Step | Does |
| --- | --- |
| `00-apt` | Debian sources: main, contrib, non-free, non-free-firmware (also for backports, updates, security), backports, no-recommends, 32-bit, base packages, GNOME Software (apt + Flatpak + firmware updates), AppImage support, podman + distrobox, zenity |
| `10-backports` | Kernel, AMD firmware, Mesa (64 + 32-bit), gamescope from backports |
| `20-steam` | Steam + `steam-devices` (controller rules) from Debian, with all its recommended 64/32-bit libraries |
| `30-umbriel` | Umbriel from Noctalia's apt repo |
| `40-dux` | Quickshell (backports) + Dux Shell and apps from Dux Labs' OBS repos |
| `50-files` | Copies `files/system/` to `/` (incl. zram swap = RAM size, and `vm.max_map_count` for games), enables my Umbriel helper services, podman |
| `60-eac` | Epic's Debian kernel options, then `update-grub` |
| `70-snapper` | Snapper on `/`, hourly/daily snapshots, snapshot before/after every apt run |
| `75-swap` | 20 GiB swapfile in its own Btrfs subvolume (for Star Citizen), skipped if you already have disk swap |
| `80-flatpak` | Flathub + apps in `packages/flatpaks.txt` (Faugus, ProtonPlus, Gear Lever, DistroShelf, Firefox, Flatseal) |
| `90-security` | ufw (block incoming), AppArmor |
| `95-lact` | LACT `.deb` from GitHub, checked by sha256 |
| `99-cleanup` | `autoremove`, `clean` |

Change packages in `packages/*.txt`, versions in `config.env`.

## Differences from my Bazzite image

| Bazzite | Here | Why |
| --- | --- | --- |
| Image + `bootc` rollback | Snapper snapshots | Debian has no official image tool |
| `oo7` passwords | GNOME Keyring | oo7 isn't in Debian |
| `umbriel-nightly` (Terra) | `umbriel` (Noctalia repo) | Debian repo has no nightly |
| LACT from Terra | LACT `.deb` from GitHub | Not in Debian |
| Helpers in `/usr/libexec` | `/usr/local/libexec` | Keeps my files apart from Debian's |
| EAC: 2 boot options | 4 boot options | Epic's Debian steps also add lockdown + kexec |
| GNOME present | No GNOME | Minimal install |

---

## Good to know

- **Swap:** zram (same size as RAM) is used first, and disk swap is overflow. It's sized for the Star Citizen LUG helper: RAM + disk swap ≥ 48 GiB, since it doesn't count zram. Change `SWAPFILE_GB` in `config.env`. Hibernation won't work (EAC's lockdown blocks it).
- **GNOME Software** may download updates in the background. You can turn that off in its settings.
- **No recommended packages** are installed (`APT::Install-Recommends false`), apart from Steam's. If an app misses an extra, add it to `packages/base.txt`.
- **Firewall** blocks incoming. Steam Remote Play or LAN games may need a port: `sudo ufw allow ...`.
- **LACT** is pinned to 0.10.1. For a newer one, update the version and sha256 in `config.env`.
- **Bluetooth:** if `check.sh` finds no adapter, look up your board's Bluetooth chip and install its firmware package from Debian's non-free-firmware (for example `firmware-realtek` or `firmware-mediatek`). If headphone media buttons don't work, try `mpris-proxy` (from BlueZ).
- **AppImages:** if one won't start, try `./App.AppImage --appimage-extract-and-run`.
- **Rollback:** Snapper undoes apt changes. There's no "boot the previous system" like Bazzite.

## Not confirmed yet

`check.sh` and the install steps warn if any of these are missing:

- **Umbriel on Debian:** Noctalia's Debian docs don't mention `umbriel-session.target`, the login entry or the screen-sharing portal.
- **GNOME Keyring:** whether it provides the passwords portal, and unlocks at login with greetd.
- **Epic's Debian page** blocked my fetch. The EAC options match what was checked earlier.

## Sources

- Backports: https://backports.debian.org/Instructions/
- Umbriel: https://docs.noctalia.dev/umbriel/installation/
- Dux Shell: https://duxlabs.dev/docs/dms/installation · repos: https://duxlabs.dev/docs/repo/#debian
- EAC v2 requirements: https://onlineservices.epicgames.com/news/introducing-easy-anti-cheat-linux-v2 · setup: https://www.easy.ac/support/articles#linux-setup
- Flathub: https://flathub.org/setup/Debian
- LACT: https://github.com/ilya-zlobintsev/LACT
