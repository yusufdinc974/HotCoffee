"""Backup and restore of everything HotCoffee keeps for you.

A backup is one .tar.gz in backup.folder (~/.local/share/hotcoffee/backups
by default):
settings (~/.config/hotcoffee), your quests, XP and badges, your calendar,
the launcher's memory, and, if you ask, the downloaded wallpapers. Sign-ins
(web app profiles), caches and anything that is only a copy of something
else stay out. A manifest.json inside says what is there.

Restoring first backs up what you have now ("before-restore"), then puts
the files back; only paths HotCoffee knows are ever written.
"""
import io
import json
import os
import tarfile
import time
from pathlib import Path

HOME = Path.home()
VERSION = 1


def places(config_dir, state_dir, data_dir):
    """name inside the archive -> real path. Folders are taken whole."""
    return {
        "config/settings.json": config_dir / "settings.json",
        "config/khal.conf": config_dir / "khal.conf",
        "config/snapshots.json": config_dir / "snapshots.json",
        "state/game.json": state_dir / "game.json",
        "state/launcher.json": state_dir / "launcher.json",
        "state/history.jsonl": state_dir / "history.jsonl",
        "state/usage.json": state_dir / "usage.json",
        "data/calendar": data_dir / "calendar",
    }


WALLPAPERS = "data/wallpapers"


DEFAULT = Path(os.environ.get("XDG_DATA_HOME", HOME / ".local/share")) / "hotcoffee" / "backups"


def folder(settings):
    f = (settings.get("backup") or {}).get("folder")
    return Path(os.path.expanduser(f)) if f else DEFAULT


def make(settings, config_dir, state_dir, data_dir, label="", wallpapers=None):
    """Write one backup; returns its path."""
    out_dir = folder(settings)
    out_dir.mkdir(parents=True, exist_ok=True)
    if wallpapers is None:
        wallpapers = (settings.get("backup") or {}).get("wallpapers", False)
    stamp = time.strftime("%Y%m%d-%H%M%S")
    path = out_dir / ("hotcoffee-%s%s.tar.gz" % (stamp, "-" + label if label else ""))
    what = places(config_dir, state_dir, data_dir)
    if wallpapers:
        what[WALLPAPERS] = data_dir / "wallpapers"
    inside = []
    with tarfile.open(path, "w:gz") as tar:
        for name, real in what.items():
            if real.exists():
                tar.add(str(real), arcname=name)
                inside.append(name)
        manifest = json.dumps({"version": VERSION, "made": time.time(), "label": label,
                               "theme": settings.get("theme", ""), "inside": inside}, indent=1).encode()
        info = tarfile.TarInfo("manifest.json")
        info.size = len(manifest)
        info.mtime = int(time.time())
        tar.addfile(info, io.BytesIO(manifest))
    return path


def manifest(path):
    try:
        with tarfile.open(path, "r:gz") as tar:
            return json.load(tar.extractfile("manifest.json"))
    except (OSError, KeyError, tarfile.TarError, ValueError, TypeError):
        return None


def listing(settings):
    """Newest first: [{path, name, made, label, size, wallpapers}]."""
    out = []
    for p in sorted(folder(settings).glob("hotcoffee-*.tar.gz"), reverse=True):
        m = manifest(p) or {}
        out.append({"path": str(p), "name": p.name, "made": m.get("made", p.stat().st_mtime), "label": m.get("label", ""),
                    "size": p.stat().st_size, "theme": m.get("theme", ""), "wallpapers": WALLPAPERS in (m.get("inside") or []),
                    "ok": bool(m)})
    return out


def prune(settings):
    """Keep the newest backup.keep automatic backups; ones you made by hand stay."""
    keep = int((settings.get("backup") or {}).get("keep", 7))
    autos = [b for b in listing(settings) if b["label"] == "auto"]
    gone = []
    for b in autos[keep:]:
        Path(b["path"]).unlink(missing_ok=True)
        gone.append(b["name"])
    return gone


def due(settings):
    """An automatic backup is due: none in the last day."""
    if not (settings.get("backup") or {}).get("auto", True):
        return False
    autos = [b for b in listing(settings) if b["label"] == "auto"]
    return not autos or time.time() - autos[0]["made"] > 86400


def restore(path, settings, config_dir, state_dir, data_dir):
    """Put a backup back. Returns (the safety backup made first, what was restored)."""
    path = Path(path).expanduser()
    if not manifest(path):
        raise RuntimeError("Not a HotCoffee backup: %s" % path)
    safety = make(settings, config_dir, state_dir, data_dir, label="before-restore", wallpapers=False)
    roots = dict(places(config_dir, state_dir, data_dir))
    roots[WALLPAPERS] = data_dir / "wallpapers"
    done = []
    with tarfile.open(path, "r:gz") as tar:
        for member in tar.getmembers():
            if member.name == "manifest.json" or not (member.isfile() or member.isdir()):
                continue
            # which known place is this under? anything else is skipped
            top = next((n for n in roots if member.name == n or member.name.startswith(n + "/")), None)
            if not top or ".." in Path(member.name).parts:
                continue
            target = roots[top] / Path(member.name).relative_to(top) if member.name != top else roots[top]
            if member.isdir():
                target.mkdir(parents=True, exist_ok=True)
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            data = tar.extractfile(member).read()
            tmp = target.with_name(target.name + ".restoring")
            tmp.write_bytes(data)
            tmp.replace(target)
            if top not in done:
                done.append(top)
    return safety, done
