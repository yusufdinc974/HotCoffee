"""Clipboard history for the Clipboard window: what cliphist keeps, the
pictures in it (decoded once into a cache folder so the window can show
them), and pinned items that stay when the history is cleared.

cliphist does the keeping; this only reads it. Pins live in clip-pins.json
in the state folder, pinned pictures next to it in clip-pins/.
"""
import hashlib
import json
import re
import shutil
import subprocess
from pathlib import Path

BINARY = re.compile(r"^\[\[ binary data (?P<size>[\d.]+ \w+) (?P<fmt>\w+)(?: (?P<w>\d+)x(?P<h>\d+))? \]\]$")


def parse_list(text):
    """`cliphist list` lines ("id<TAB>preview") as rows, newest first."""
    rows = []
    for line in text.splitlines():
        cid, tab, preview = line.partition("\t")
        if not tab or not cid.isdigit():
            continue
        m = BINARY.match(preview.strip())
        if m:
            rows.append({"id": cid, "kind": "image", "text": "", "fmt": m["fmt"], "size": m["size"],
                         "w": int(m["w"] or 0), "h": int(m["h"] or 0)})
        else:
            rows.append({"id": cid, "kind": "text", "text": preview})
    return rows


def config_text(max_items):
    """cliphist reads this file on every store: how much it keeps."""
    return "max-items %d\n" % max(10, min(5000, int(max_items)))


def write_config(config_home, max_items):
    path = Path(config_home) / "cliphist" / "config"
    path.parent.mkdir(parents=True, exist_ok=True)
    text = config_text(max_items)
    if not path.exists() or path.read_text() != text:
        path.write_text(text)
    return path


# ---------- pins ----------

def pins_file(state_dir):
    return Path(state_dir) / "clip-pins.json"


def load_pins(state_dir):
    try:
        pins = json.loads(pins_file(state_dir).read_text())
        return [p for p in pins if isinstance(p, dict) and p.get("kind") in ("text", "image")]
    except (OSError, ValueError):
        return []


def save_pins(state_dir, pins):
    path = pins_file(state_dir)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(pins, ensure_ascii=False, indent=1) + "\n")


def pin_text(state_dir, text):
    """Pin a piece of text (once: pinning it again moves it to the top)."""
    pins = [p for p in load_pins(state_dir) if not (p["kind"] == "text" and p.get("text") == text)]
    save_pins(state_dir, [{"kind": "text", "text": text}] + pins)


def pin_image(state_dir, data, fmt="png"):
    digest = hashlib.sha1(data).hexdigest()[:16]
    folder = Path(state_dir) / "clip-pins"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / f"{digest}.{fmt}"
    path.write_bytes(data)
    pins = [p for p in load_pins(state_dir) if p.get("file") != str(path)]
    save_pins(state_dir, [{"kind": "image", "file": str(path), "fmt": fmt}] + pins)


def unpin(state_dir, index):
    pins = load_pins(state_dir)
    if not 0 <= index < len(pins):
        return False
    gone = pins.pop(index)
    if gone["kind"] == "image":
        Path(gone["file"]).unlink(missing_ok=True)
    save_pins(state_dir, pins)
    return True


# ---------- reading cliphist ----------

def have():
    return bool(shutil.which("cliphist"))


def history(limit=200):
    if not have():
        return []
    out = subprocess.run(["cliphist", "-preview-width", "400", "list"], capture_output=True, text=True, errors="replace").stdout
    return parse_list(out)[:limit]


def decode(cid):
    return subprocess.run(["cliphist", "decode"], input=(cid + "\t\n").encode(), capture_output=True).stdout


def picture(cache_dir, row):
    """A picture from the history as a file the window can show (decoded once)."""
    path = Path(cache_dir) / f"{row['id']}.{row.get('fmt') or 'png'}"
    if not path.exists():
        data = decode(row["id"])
        if not data:
            return ""
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
    return str(path)


def tidy_cache(cache_dir, keep_ids):
    """Forget decoded pictures whose history item is gone."""
    folder = Path(cache_dir)
    if folder.is_dir():
        for path in folder.iterdir():
            if path.stem not in keep_ids:
                path.unlink(missing_ok=True)


def listing(state_dir, cache_dir, limit=200):
    """Pins first, then the history, as one list for the window."""
    pins = [dict(p, pinned=True, pin=i) for i, p in enumerate(load_pins(state_dir))]
    rows = history(limit)
    for row in rows:
        if row["kind"] == "image":
            row["file"] = picture(cache_dir, row)
    tidy_cache(cache_dir, {r["id"] for r in rows})
    return {"missing": not have(), "pins": pins, "items": rows}
