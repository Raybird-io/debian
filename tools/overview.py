#!/usr/bin/env python3
"""Build docs/overview.html, a one-page visual summary of this recipe.

Reads the recipe files (steps, package lists, config.env, files/system) so the
page always matches the repo. Run after changing anything:

    python3 tools/overview.py

Only the LAYERS list below is written by hand: update it if the stack changes.
"""
import json, re, datetime
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
SYS = REPO / "files/system"

# Hand-written: what each part of the desktop is and where it comes from.
LAYERS = [
    ("Base", "Debian 13 trixie", "Debian main, contrib, non-free, non-free-firmware"),
    ("Kernel, firmware, Mesa", "Newer for the RX 9070 XT", "trixie-backports (signed kernel)"),
    ("Compositor", "Umbriel", "pkg.noctalia.dev (NickH repo)"),
    ("Shell and apps", "Dux Modular Shell, Dux Files, Edit, Search, Calendar", "Dux Labs OBS repo; quickshell from backports"),
    ("Windows/X11 games", "xwayland-satellite", "Dux Labs OBS repo"),
    ("File pickers", "Dux Files (GTK fallback)", "xdg-desktop-portal"),
    ("Apt + Flatpak updates", "Dux System Updater (dms system update)", "Dux shell"),
    ("Apps + firmware", "GNOME Software (no background downloads)", "Debian + Flathub + fwupd"),
    ("Snapshots", "Snapper + Btrfs Assistant", "Debian; snapshot before and after every apt run"),
    ("Security", "Secure Boot, lockdown, ufw, AppArmor, daily security updates", "Debian (unattended-upgrades, security only)"),
]


def strip(line):
    return re.sub(r"#.*", "", line).strip()


def short(t):
    """First phrase of a comment, for a group heading."""
    if len(t) > 40:
        t = re.sub(r"\s*\([^)]*\)", "", t)
    return re.split(r"\. |: ", t, maxsplit=1)[0].rstrip(".")


def groups(path):
    """Package list -> [(group title, [packages])], grouped by blank-line blocks."""
    out, title, pkgs = [], "", []
    for raw in path.read_text().splitlines() + [""]:
        line = raw.strip()
        if not line:
            if pkgs:
                out.append((title, pkgs))
            title, pkgs = "", []
        elif line.startswith("#"):
            if pkgs:  # a comment after packages starts a new group
                out.append((title, pkgs))
                title, pkgs = "", []
            if not title:
                title = short(line.lstrip("# "))
        else:
            pkgs.append(strip(line))
    # Drop a header-only first block (file description) and merge untitled
    return [(t or "Other", p) for t, p in out]


def steps():
    out = []
    for f in sorted((REPO / "steps").glob("[0-9][0-9]-*.sh")):
        text = f.read_text()
        num, name = f.stem.split("-", 1)
        comments = [l[2:] for l in text.splitlines()[1:6] if l.startswith("# ")]
        what = comments[0] if comments else ""
        inline = {}
        for m in re.finditer(r"(?:apt_install|apt-get install) ([^\n]+)", text):
            args = strip(m.group(1))
            g = "From trixie-backports" if "trixie-backports" in args else "Installed in the step"
            if num == "30":
                g = "Login screen (LOGIN=dux-greeter)"
            for w in args.split():
                if not w.startswith(("-", "$", '"$')) and w != "trixie-backports":
                    inline.setdefault(g, []).append(w)
        on = []
        for m in re.finditer(r"systemctl (?:--global )?(enable|add-wants)(?: --now)? ([^\n|&]+)", text):
            on += [w for w in m.group(2).split() if not w.startswith("-") and w != "umbriel-session.target"]
        if "ufw --force enable" in text:
            on.append("ufw")
        pk = []
        for lst in re.findall(r"list (\w+\.txt)", text):  # package lists the step installs
            pk += [{"g": g, "p": p, "flat": lst == "flatpaks.txt"} for g, p in groups(REPO / "packages" / lst)]
        for g, p in inline.items():
            pk.append({"g": g, "p": p, "apt": True})
        out.append({"n": num, "id": name, "what": what, "pk": pk,
                    "on": list(dict.fromkeys(on))})
    return out


def config():
    out, note = [], []
    for line in (REPO / "config.env").read_text().splitlines():
        if line.startswith("# ") and "──" not in line and "Change these" not in line:
            note.append(line[2:])
        elif "=" in line and not line.startswith("#"):
            k, v = line.split("=", 1)
            if not k.endswith("SHA256"):
                out.append({"k": k, "v": v.strip('"'), "note": " ".join(note)})
            note = []
        elif not line.strip():
            note = []
    return out


def ini(path):
    rows = []
    for line in path.read_text().splitlines():
        line = line.strip()
        if "=" in line and not line.startswith("#"):
            k, v = line.split("=", 1)
            rows.append({"k": k.strip(), "v": v.strip()})
    return rows


def pins():
    out = []
    for f in sorted((SYS / "etc/apt/preferences.d").glob("*")):
        pk = re.search(r"^Package: (.+)$", f.read_text(), re.M)
        why = [l[2:] for l in f.read_text().splitlines() if l.startswith("# ")]
        if pk:
            out.append({"p": pk.group(1).split(), "why": " ".join(why)})
    return out


def eac():
    t = (SYS / "etc/default/grub.d/eac.cfg").read_text()
    m = re.search(r'GRUB_CMDLINE_LINUX_DEFAULT="\$GRUB_CMDLINE_LINUX_DEFAULT ([^"]+)"', t)
    return m.group(1).split() if m else []


cfg = config()
login = next((c["v"] for c in cfg if c["k"] == "LOGIN"), "tty")
data = {
    "steps": steps(),
    "layers": [{"a": a, "b": b, "c": c} for a, b, c in LAYERS],
    "config": cfg,
    "mime": [r for r in ini(SYS / "etc/xdg/mimeapps.list")],
    "portals": ini(SYS / "etc/xdg-desktop-portal/umbriel-portals.conf"),
    "pins": pins(),
    "eac": eac(),
    "sysctl": ini(SYS / "etc/sysctl.d/80-gaming.conf"),
    "zram": ini(SYS / "etc/systemd/zram-generator.conf"),
    "modules": [m for f in sorted((SYS / "etc/modules-load.d").glob("*.conf")) for m in map(strip, f.read_text().splitlines()) if m],
    "login": login,
    "date": datetime.date.today().strftime("%-d %b %Y"),
}
html = (REPO / "tools/overview.template.html").read_text()
blob = json.dumps(data, ensure_ascii=False).replace("</", "<\\/")
out = REPO / "docs/overview.html"
out.parent.mkdir(exist_ok=True)
out.write_text(html.replace("/*DATA*/null", blob))
print(f"Wrote {out.relative_to(REPO)}")
