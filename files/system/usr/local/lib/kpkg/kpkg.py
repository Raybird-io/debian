#!/usr/bin/python3
"""Packages (kpkg): a small personal apt front-end in the Dux look.

Runs as you. Reads package info with python3-apt and `apt-cache`.
Changes go through `pkexec /usr/local/libexec/kpkg-helper ...` (Dux asks for your password).
Colours come from Dux Shell's ~/.cache/dms/dms-colors.json and follow it live.
"""
import glob
import json
import os
import re
import subprocess
import sys
import threading
from pathlib import Path
from urllib.parse import urlparse

import apt
from PySide6.QtCore import (QFileSystemWatcher, QObject, QProcess, Property,
                            QUrl, Signal, Slot)
from PySide6.QtGui import QGuiApplication, QIcon
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtQuickControls2 import QQuickStyle

HERE = Path(__file__).resolve().parent
HELPER = "/usr/local/libexec/kpkg-helper"
COLORS_FILE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "dms" / "dms-colors.json"

# Dux Shell's own fallbacks (quickshell/Common/Theme.qml), used when no colours file exists.
FALLBACK = {
    "primary": "#9ccbfb", "on_primary": "#003355", "primary_container": "#1976d2",
    "on_primary_container": "#d1e4ff", "secondary_container": "#3a4857",
    "on_secondary_container": "#d6e4f7", "tertiary_container": "#292b2f",
    "on_tertiary_container": "#e0e0ff", "error": "#ffb4ab", "error_container": "#93000a",
    "on_error_container": "#ffdad6", "surface": "#101418", "on_surface": "#e0e2e8",
    "on_surface_variant": "#c4c7c5", "surface_container_lowest": "#0e1013",
    "surface_container_low": "#181a1d", "surface_container": "#1e2023",
    "surface_container_high": "#292b2f", "surface_container_highest": "#343740",
    "outline": "#8e9099", "outline_variant": "#44474e",
}


def human_size(n):
    n = float(n or 0)
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024


def read_sources():
    """All apt source entries: file, URIs, suites, enabled."""
    out = []
    files = ["/etc/apt/sources.list"] + sorted(glob.glob("/etc/apt/sources.list.d/*"))
    for f in files:
        try:
            text = Path(f).read_text(errors="replace")
        except OSError:
            continue
        if f.endswith(".sources"):  # deb822 format: blocks separated by empty lines
            for block in re.split(r"\n\s*\n", text):
                fields = {}
                for line in block.splitlines():
                    if line.startswith("#") or ":" not in line or line[:1].isspace():
                        continue
                    k, v = line.split(":", 1)
                    fields[k.strip().lower()] = v.strip()
                if "uris" in fields:
                    out.append({
                        "file": f, "uris": fields["uris"].split(),
                        "suites": fields.get("suites", ""),
                        "components": fields.get("components", ""),
                        "enabled": fields.get("enabled", "yes").lower() != "no",
                    })
        elif f.endswith(".list"):
            for line in text.splitlines():
                s = line.strip()
                enabled = not s.startswith("#")
                s = s.lstrip("#").strip()
                m = re.match(r"^deb\s+(\[[^\]]*\]\s+)?(\S+)\s+(\S+)\s*(.*)$", s)
                if m:
                    out.append({"file": f, "uris": [m.group(2)], "suites": m.group(3),
                                "components": m.group(4), "enabled": enabled})
    return out


def host_of(uri):
    return (urlparse(uri).hostname or uri).lower()


class Backend(QObject):
    loadingChanged = Signal()
    installedChanged = Signal()
    themeChanged = Signal()
    searchResults = Signal(list)
    jobLine = Signal(str)
    jobFinished = Signal(bool, str)
    plan = Signal(str, "QVariantList", "QVariantMap")
    error = Signal(str)
    _loaded = Signal(list, list, object)  # worker thread -> main thread

    def __init__(self):
        super().__init__()
        self._loading = False
        self._installed = []
        self._sources = []
        self._cache = None
        self._theme = {}
        self._job = None
        self._watch = QFileSystemWatcher(self)
        self._watch.fileChanged.connect(self._reload_theme)
        self._watch.directoryChanged.connect(self._reload_theme)
        self._loaded.connect(self._apply)
        self._reload_theme()

    # ---------- theme (Dux colours) ----------
    def _reload_theme(self, *_):
        data, mode = {}, "dark"
        try:
            raw = json.loads(COLORS_FILE.read_text())
            mode = raw.get("mode") or mode
            colors = raw.get("colors", {})
            scheme = colors.get(mode) if isinstance(colors.get(mode), dict) else None
            if scheme is None:  # matugen layout: colors.<key>.<mode>.color
                scheme = {k: (v.get(mode) or {}).get("color") for k, v in colors.items()
                          if isinstance(v, dict)}
            for k, v in scheme.items():
                if isinstance(v, dict):
                    v = v.get("color")
                if isinstance(v, str) and v.startswith("#"):
                    data[k] = v
        except (OSError, ValueError, AttributeError):
            pass
        theme = dict(FALLBACK)
        theme.update(data)
        theme["dark"] = mode != "light"
        self._theme = theme
        # keep watching (editors and matugen replace the file, which drops the watch)
        for p in (str(COLORS_FILE), str(COLORS_FILE.parent)):
            if os.path.exists(p) and p not in self._watch.files() + self._watch.directories():
                self._watch.addPath(p)
        self.themeChanged.emit()

    @Property("QVariantMap", notify=themeChanged)
    def theme(self):
        return self._theme

    # ---------- loading ----------
    @Property(bool, notify=loadingChanged)
    def loading(self):
        return self._loading

    @Property("QVariantList", notify=installedChanged)
    def installed(self):
        return self._installed

    @Property("QVariantList", notify=installedChanged)
    def sources(self):
        return self._sources

    @Slot()
    def reload(self):
        if self._loading:
            return
        self._loading = True
        self.loadingChanged.emit()
        threading.Thread(target=self._load, daemon=True).start()

    def _load(self):
        try:
            cache = apt.Cache()
            sources = read_sources()
            rows = []
            for pkg in cache:
                if not pkg.is_installed or pkg.is_auto_installed:
                    continue
                rows.append(self._row(pkg, pkg.installed, sources))
            rows.sort(key=lambda r: r["name"])
            counts = {}
            for r in rows:
                if r["file"]:
                    counts[r["file"]] = counts.get(r["file"], 0) + 1
            src_rows = [dict(s, uris=" ".join(s["uris"]), count=counts.get(s["file"], 0),
                             thirdParty=not any("debian.org" in host_of(u) for u in s["uris"]))
                        for s in sources]
            self._loaded.emit(rows, src_rows, cache)
        except Exception as e:  # show it in the app instead of crashing
            self.error.emit(f"Could not read the package list: {e}")
            self._loaded.emit(self._installed, self._sources, self._cache)

    @Slot(list, list, object)
    def _apply(self, rows, src_rows, cache):
        self._installed, self._sources, self._cache = rows, src_rows, cache
        self._loading = False
        self.installedChanged.emit()
        self.loadingChanged.emit()

    def _origin(self, ver, sources):
        """(label, kind, file) for where this version comes from."""
        for o in ver.origins:
            if not o.site:  # the "now" entry: what dpkg has, not a repo
                continue
            if o.origin == "Debian":
                if o.archive.endswith("-backports"):
                    kind, label = "debian", "Backports"
                elif "security" in o.label.lower():
                    kind, label = "debian", "Security"
                else:
                    kind, label = "debian", "Debian"
            else:
                kind, label = "third", o.label or o.origin or o.site
            f = next((s["file"] for s in sources
                      if any(host_of(u) == o.site.lower() for u in s["uris"])), "")
            return label, kind, f
        return "Local .deb", "local", ""

    def _row(self, pkg, ver, sources):
        label, kind, f = self._origin(ver, sources)
        cand = pkg.candidate
        return {
            "name": pkg.name, "summary": ver.summary or "", "version": ver.version,
            "size": human_size(ver.installed_size), "sizeBytes": int(ver.installed_size or 0),
            "origin": label, "kind": kind, "file": f, "installed": pkg.is_installed,
            "upgradable": bool(pkg.is_installed and pkg.is_upgradable),
            "candidate": cand.version if cand else "",
        }

    # ---------- details ----------
    @Slot(str, result="QVariantMap")
    def details(self, name):
        if self._cache is None or name not in self._cache:
            return {}
        pkg = self._cache[name]
        ver = pkg.installed or pkg.candidate
        if ver is None:
            return {}
        row = self._row(pkg, ver, self._sources_raw())
        deps = []
        for d in ver.dependencies:
            alt = " | ".join(dict.fromkeys(b.name for b in d.or_dependencies))
            if alt not in deps:
                deps.append(alt)
        # installed packages that need this one (Depends / Pre-Depends of their installed version)
        rdeps = set()
        for r in pkg._pkg.rev_depends_list:
            cur = r.parent_pkg.current_ver
            if (r.dep_type_untranslated in ("Depends", "PreDepends") and cur is not None
                    and r.parent_ver.id == cur.id):
                rdeps.add(r.parent_pkg.name)
        rdeps = sorted(rdeps)
        row.update({
            "description": ver.description or ver.summary or "", "homepage": ver.homepage or "",
            "section": ver.section or "", "depends": deps, "requiredBy": rdeps,
            "auto": pkg.is_installed and pkg.is_auto_installed,
            "essential": bool(pkg.essential),
        })
        return row

    def _sources_raw(self):
        return [dict(s, uris=s["uris"].split()) for s in self._sources]

    # ---------- search ----------
    @Slot(str)
    def search(self, text):
        text = text.strip()
        if len(text) < 2 or self._cache is None:
            self.searchResults.emit([])
            return
        threading.Thread(target=self._search, args=(text,), daemon=True).start()

    def _search(self, text):
        try:
            words = text.split()
            out = subprocess.run(["apt-cache", "search", "--", *[re.sub(r"([.^$*+?()\[\]{}|\\])", r"\\\1", w) for w in words]],
                                 capture_output=True, text=True, timeout=30).stdout
            names = [ln.split(" - ", 1)[0] for ln in out.splitlines() if " - " in ln]
            # best matches first: exact name, then name starts with, then name contains
            q = text.lower()
            names.sort(key=lambda n: (n != q, not n.startswith(q), q not in n, n))
            rows, sources = [], self._sources_raw()
            for n in names[:300]:
                if n in self._cache:
                    pkg = self._cache[n]
                    ver = pkg.installed or pkg.candidate
                    if ver is not None:
                        rows.append(self._row(pkg, ver, sources))
            self.searchResults.emit(rows)
        except Exception as e:
            self.error.emit(f"Search failed: {e}")

    # ---------- plan (dry run as you, nothing changes) ----------
    @Slot(str, "QVariantList")
    def preview(self, action, names):
        """Ask apt what would happen (apt-get -s needs no password), then show it."""
        threading.Thread(target=self._preview, args=(action, list(names)), daemon=True).start()

    def _preview(self, action, names):
        cmd = ["apt-get", "-s", "-o", "Debug::NoLocking=1"]
        if action == "autoremove":
            cmd += ["autoremove", "--purge"]
        elif action == "install-file":
            cmd += ["install", "--", os.path.realpath(names[0])]
        else:
            cmd += [action, "--", *names]
        r = subprocess.run(cmd, capture_output=True, text=True,
                           env=dict(os.environ, LC_ALL="C.UTF-8"))
        inst, rem = [], []
        for ln in r.stdout.splitlines():
            m = re.match(r"^(Inst|Remv|Purg) (\S+)", ln)
            if m:
                (inst if m.group(1) == "Inst" else rem).append(m.group(2))
        info = {"install": inst, "remove": rem, "ok": r.returncode == 0,
                "message": (r.stderr.strip() or r.stdout.strip())[-1500:] if r.returncode else ""}
        self.plan.emit(action, names, info)

    # ---------- run (as root through pkexec) ----------
    @Slot(str, "QVariantList")
    def run(self, action, names):
        if self._job is not None:
            return
        args = [HELPER, action]
        if action == "install-file":
            args.append(os.path.realpath(names[0]))
        elif action not in ("update", "autoremove"):
            args += list(names)
        self._job = QProcess(self)
        self._job.setProcessChannelMode(QProcess.MergedChannels)
        self._job.readyReadStandardOutput.connect(self._on_output)
        self._job.finished.connect(self._on_finished)
        self._job.errorOccurred.connect(self._on_error)
        self.jobLine.emit("$ pkexec " + " ".join(args))
        self._job.start("pkexec", args)

    def _on_output(self):
        data = bytes(self._job.readAllStandardOutput()).decode(errors="replace")
        for ln in data.replace("\r", "\n").splitlines():
            if ln.strip():
                self.jobLine.emit(ln)

    def _on_finished(self, code, _status):
        self._job = None
        msgs = {0: "Done.", 126: "Cancelled (password dialog closed).",
                127: "Not authorised, or pkexec / kpkg-helper missing."}
        self.jobFinished.emit(code == 0, msgs.get(code, f"Failed (exit code {code}). See the log."))
        self.reload()

    def _on_error(self, err):
        if err == QProcess.FailedToStart:
            self._job = None
            self.jobFinished.emit(False, "Could not start pkexec. Is the pkexec package installed?")

    @Property(str, constant=True)
    def startFile(self):
        args = [a for a in sys.argv[1:] if a.endswith(".deb")]
        if not args:
            return ""
        a = args[0]
        if a.startswith("file://"):
            a = QUrl(a).toLocalFile()
        return os.path.realpath(a)

    @Slot(str, result=str)
    def localPath(self, url):
        return QUrl(url).toLocalFile() or url


def main():
    QGuiApplication.setDesktopFileName("dev.kriss.kpkg")
    app = QGuiApplication(sys.argv)
    app.setApplicationName("kpkg")
    app.setApplicationDisplayName("Packages")
    app.setWindowIcon(QIcon.fromTheme("system-software-install"))
    QQuickStyle.setStyle("Material")
    backend = Backend()
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("backend", backend)
    engine.load(QUrl.fromLocalFile(str(HERE / "Main.qml")))
    if not engine.rootObjects():
        sys.exit(1)
    backend.reload()
    code = app.exec()
    del engine  # close the UI before the backend goes away
    sys.exit(code)


if __name__ == "__main__":
    main()
