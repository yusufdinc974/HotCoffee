#!/usr/bin/env python3
"""Rebuild setup/wallpapers.json from the wallhaven ids in themes/*.json.

    python3 setup/wallpaper_manifest.py

For every picture it asks wallhaven's API once (slowly, inside its rate
limit) for the file's address, size, resolution and uploader, so the
installer can show who made each picture and download it without asking
the API again. Pictures already in the manifest are kept as they are.
"""
import json
import sys
import time
import urllib.request
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = HERE.parent
OUT = HERE / "wallpapers.json"
ORDER = ["mint", "lavender", "sakura", "peach", "classic", "night", "amber", "deep-sea"]
ABOUT = ("The wallpapers of every theme: wallhaven.cc pictures, downloaded at install, never stored in this repo. "
         "Made by setup/wallpaper_manifest.py.")


def ask(wall_id):
    request = urllib.request.Request(f"https://wallhaven.cc/api/v1/w/{wall_id}", headers={"User-Agent": "hotcoffee-manifest/1.0"})
    with urllib.request.urlopen(request, timeout=60) as reply:
        d = json.load(reply)["data"]
    return {"page": d["url"], "file": d["path"], "uploader": (d.get("uploader") or {}).get("username", ""),
            "resolution": d.get("resolution", ""), "bytes": d.get("file_size", 0), "source": d.get("source", "")}


def main():
    try:
        old = json.loads(OUT.read_text())
    except (OSError, ValueError):
        old = {}
    out = {}
    themes = sorted(REPO.glob("themes/*.json"), key=lambda p: (ORDER.index(p.stem) if p.stem in ORDER else 99, p.stem))
    for path in themes:
        for wall_id in json.loads(path.read_text()).get("wallpapers", []):
            if wall_id in old:
                out[wall_id] = dict(old[wall_id], theme=path.stem)
                continue
            for attempt in range(4):
                try:
                    out[wall_id] = {"theme": path.stem, **ask(wall_id)}
                    print(path.stem, wall_id, out[wall_id]["uploader"], flush=True)
                    break
                except OSError as error:
                    print(f"  {wall_id}: {error}, trying again", file=sys.stderr)
                    time.sleep(10)
            time.sleep(1.4)   # wallhaven allows 45 requests a minute
    lines = [f'  "{k}": ' + json.dumps(v, ensure_ascii=False) for k, v in out.items()]
    OUT.write_text('{\n  "_about": ' + json.dumps(ABOUT) + ",\n" + ",\n".join(lines) + "\n}\n")
    print(f"{len(out)} pictures in {OUT}")


if __name__ == "__main__":
    main()
