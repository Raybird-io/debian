# debian-umbriel

My Bazzite setup, rebuilt on **Debian 13 (Trixie)**: Umbriel + Dux Shell and Dux apps, a newer kernel and Mesa from backports, Steam, Flatpak, EAC v2 boot options, snapshots, firewall.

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

Before rebooting, set up the Dux Greeter once as your user (one command per line): `dms-greeter install`, `dms-greeter sync`, `dms-greeter status`. Then reboot, log in on the Dux login screen, and run `./check.sh` in a terminal (`Super+T`). Everything should say OK.

Text screens (Ctrl+Alt+F3) stay available for fixing things. Black screen at login: see "Dux Greeter" below.

**Used Ventoy to install?** Remove Ventoy's Secure Boot (MOK) key afterwards, or Easy Anti-Cheat won't run. Check with `mokutil --list-enrolled`. If Ventoy's is the only key there, run `sudo mokutil --reset`, pick a one-time password, reboot and confirm in the blue MOK screen.

If `~/.config/umbriel/` exists, Umbriel ignores the config in `/etc/xdg/umbriel/`. Move it: `mv ~/.config/umbriel ~/.config/umbriel.old`.

---

## Who does what

One tool per job, so nothing fights over the same thing.

| Job | Tool |
| --- | --- |
| Windows, workspaces | Umbriel |
| Bar, launcher, notifications, clipboard, lock screen, password pop-ups (polkit) | Dux Shell |
| Login | Dux Greeter (default; niri only draws the login screen), or text login on tty1 as backup (`LOGIN` in `config.env`) |
| Screen sharing, open/save dialogs | Portals: Umbriel, Dux Files, GTK as fallback |
| USB drives | udisks2 + udiskie (auto-mount), gvfs |
| Default apps | Firefox (links, web pages, PDFs, images), Dux Files (folders), Dux Edit (text), GNOME Software (`.deb`). Set in `files/system/etc/xdg/mimeapps.list` |
| Saved passwords | GNOME Keyring |
| Network / Bluetooth / sound | NetworkManager / BlueZ / PipeWire |
| Seeing / installing / removing apt packages | Packages app (`kpkg`, my own, see below) |
| Updates | Dux System Updater (apt + Flatpak), GNOME Software (installing apps, firmware), unattended-upgrades (daily security fixes) |
| Snapshots | Snapper + Btrfs Assistant (visual) |

Don't add a second one of these (for example mako or polkit-gnome), or they'll clash.

---

## Security and gaming tweaks

- **Automatic security updates:** `unattended-upgrades`, daily, Debian security fixes only (`/etc/apt/apt.conf.d/52debian-umbriel-unattended`). Backports (kernel, Mesa) and Flatpaks still update through Dux's updater.
- **NTSYNC:** the `ntsync` kernel module loads at boot so Proton can use it (as Fedora 44 does). `./check.sh` shows if `/dev/ntsync` exists.
- **GameMode:** add `gamemoderun %command%` to a game's Steam launch options to use it.

## Overview page

`docs/overview.html` is a one-page visual summary of everything below, made from the repo files. After changing the recipe, rebuild it with `python3 tools/overview.py` and open it in Firefox.

## Day to day

| Task | Command |
| --- | --- |
| Update apt + Flatpak | Dux's System Updater panel, or `dms system update` |
| Firmware updates | `fwupdmgr get-updates`, then `fwupdmgr update` (or GNOME Software's Updates tab) |
| Apply repo changes | `git pull && sudo ./install.sh` |
| Run one step | `sudo ./install.sh 20-desktop` |
| List snapshots | `sudo snapper -c root list` |
| Add an AppImage | Open it with Gear Lever |
| App only on another distro | Make a container in DistroShelf (distrobox) |
| Undo an apt run | `sudo snapper -c root undochange PRE..POST` (numbers from the list) |

Backported packages (kernel, Mesa, firmware) keep updating from backports on their own.
GNOME Software doesn't download updates in the background (it would fight Dux's updater over apt); it's still used for installing apps and firmware.

## What each step does

| Step | Does |
| --- | --- |
| `10-system` | Debian sources (main, contrib, non-free, non-free-firmware, backports), apt pins and auto security updates, 32-bit, base packages (`packages/base.txt`), kernel + AMD firmware + Mesa + gamescope from backports (`packages/backports.txt`), NetworkManager takes over the network, Bluetooth, podman |
| `20-desktop` | Umbriel + its portal and quickshell (backports), Dux Shell and apps from Dux Labs' OBS repos (`packages/dux.txt`), Dux starts with every Umbriel session |
| `30-login` | Dux Greeter (default, niri draws it) or text login on tty1 (`LOGIN` in `config.env`) |
| `40-config` | Copies `files/system/` to `/` (Umbriel config, portals, default apps, zram = RAM, game sysctls, NTSYNC, EAC boot options), runs `update-grub`, enables my Umbriel helper services and GNOME Keyring |
| `50-snapshots` | Snapper + Btrfs Assistant, hourly/daily snapshots and one before/after every apt run; swapfile (`SWAPFILE_GB`) in its own subvolume |
| `60-apps` | Steam (Debian), Flathub apps (`packages/flatpaks.txt`), LACT `.deb` from GitHub checked by sha256 |
| `70-security` | ufw (block incoming; Steam Remote Play on the home network if `STEAM_REMOTE_PLAY="yes"`), AppArmor, unattended-upgrades |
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

## Look and file pickers

- **Open/save dialogs:** the portal setting sends them to **Dux Files**, with GTK only as a fallback.
- **Covered:** Flatpak apps (Firefox, Faugus, ProtonPlus, Flatseal...), Chromium/Electron apps, and any app that asks the portal for a file picker.
- **Not covered:** apps that draw their own picker, for example older GTK3 apps that don't use the portal, and Steam's own dialogs. There's no supported switch to force them; GTK's `GTK_USE_PORTAL`/`GDK_DEBUG=portals` are debug options, so I left them out.
- **Colours:** turn on GTK and Qt app theming in Dux's settings (Themes). Qt apps follow it through `qt6ct` (`QT_QPA_PLATFORMTHEME=qt6ct`, set by the recipe).

## Packages app (kpkg)

My own small apt app, because GNOME Software hides `.deb`s without app info (VS Code, Claude) and Synaptic can't open on Wayland. **Untested on my hardware.**

- **My packages:** only what I installed on purpose (`apt-mark showmanual`), with version, size and where it came from: Debian, Backports, Security, a third-party repo, or a local `.deb`. Click one to see what it needs and what needs it.
- **Find & install:** searches all of apt.
- **Repositories:** every file in `/etc/apt/sources.list.d`, third-party ones highlighted.
- **Remove / Purge / Clean up unused / Install a .deb file.** Before anything changes, it shows what apt will install or remove (a dry run, no password).
- Safe by design: the app runs as me. Only `/usr/local/libexec/kpkg-helper` runs as root, through `pkexec` (Dux asks for my password), and it does only update, install, remove, purge, autoremove and install-file.
- Colours follow Dux Shell live (`~/.cache/dms/dms-colors.json`).
- Start it from the launcher ("Packages") or `kpkg`. `kpkg file.deb` opens a `.deb` straight into the install step.

## Good to know

- **Swap:** zram (same size as RAM) is used first, and disk swap is overflow. It's sized for the Star Citizen LUG helper: RAM + disk swap ≥ 48 GiB, since it doesn't count zram. Change `SWAPFILE_GB` in `config.env`. Hibernation won't work (EAC's lockdown blocks it).
- **GNOME Software** may download updates in the background. You can turn that off in its settings.
- **Recommended packages are installed** (Debian's default), so apps come fully integrated. `/etc/apt/preferences.d/no-other-login` blocks other login screens (GDM, SDDM, LightDM) and Noctalia.
- Installed with an older version of this repo (no recommends)? Run `./tools/add-missing-recommends.sh` to see what's missing, then add `--yes` to install it.
- **Firewall** blocks incoming. Steam Remote Play or LAN games may need a port: `sudo ufw allow ...`.
- **LACT** is pinned to 0.10.1. For a newer one, update the version and sha256 in `config.env`.
- **Bluetooth:** if `check.sh` finds no adapter, look up your board's Bluetooth chip and install its firmware package from Debian's non-free-firmware (for example `firmware-realtek` or `firmware-mediatek`). If headphone media buttons don't work, enable BlueZ's `mpris-proxy`: `systemctl --user enable --now mpris-proxy`.
- **AppImages:** if one won't start, try `./App.AppImage --appimage-extract-and-run`.
- **Rollback:** Snapper undoes apt changes. There's no "boot the previous system" like Bazzite.
- **Video and email:** no default player or mail app is set. Install one, then right-click a file → Open With → set as default, or add a line to `mimeapps.list`.
- **Dux workspace widget (temporary fix):** Dux sends `umbriel msg workspace-switch 2 --output DP-1`, but Umbriel 1.0.0 needs `--index 2`. `/usr/local/bin/umbriel` rewrites only that one command and passes everything else to `/usr/bin/umbriel`. Delete it (and its line in `steps/40-config.sh`) once Dux is fixed.

## Not confirmed yet

`check.sh` and the install steps warn if any of these are missing:

- **Epic's Debian page** blocked my fetch. The EAC options match what was checked earlier.

## Dux Greeter (default login)

Dux's login screen runs on greetd. Dux doesn't support Umbriel for drawing it, so niri draws the login screen only; after login you get Umbriel + Dux. It failed at first because niri wasn't installed.

First time, after `sudo ./install.sh 30-login`, run as your user (one per line):

```bash
dms-greeter install
dms-greeter sync
dms-greeter status
sudo reboot
```

**Black screen?** Press Ctrl+Alt+F3, log in, set `LOGIN="tty"` in `config.env`, run `sudo ./install.sh 30-login` (turns greetd off, text login starts Umbriel) and reboot.

## Sources

- Backports: https://backports.debian.org/Instructions/
- Umbriel: https://docs.noctalia.dev/umbriel/installation/
- Dux Shell: https://duxlabs.dev/docs/dms/installation · repos: https://duxlabs.dev/docs/repo/#debian
- Dux Greeter: https://duxlabs.dev/docs/dms-greeter/installation
- EAC v2 requirements: https://onlineservices.epicgames.com/news/introducing-easy-anti-cheat-linux-v2 · setup: https://www.easy.ac/support/articles#linux-setup
- Flathub: https://flathub.org/setup/Debian
- LACT: https://github.com/ilya-zlobintsev/LACT
