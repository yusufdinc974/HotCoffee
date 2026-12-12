"""The calendar, kept by khal in plain .ics files (khal's own vdir layout).

HotCoffee gives khal its own config (~/.config/hotcoffee/khal.conf), so a
khal setup you already have is left alone. Events live in
~/.local/share/hotcoffee/calendar/<name>/; "local" is yours, others can be
filled by vdirsyncer (Google, Nextcloud, any CalDAV). `refresh()` writes the
next weeks to calendar.json for the shell, and a meeting that is over counts
as a finished quest (XP once).
"""
import json
import os
import shutil
import subprocess
import time
from pathlib import Path

FIELDS = ["title", "start-date", "start-time", "end-date", "end-time", "all-day", "uid", "calendar", "location"]


def khal_bin():
    return os.environ.get("HOTCOFFEE_KHAL") or shutil.which("khal")


def config(config_dir, data_dir):
    """Write our khal config: every folder under calendar/ is a calendar."""
    root = Path(data_dir) / "calendar"
    (root / "local").mkdir(parents=True, exist_ok=True)
    conf = Path(config_dir) / "khal.conf"
    lines = ["[calendars]"]
    for folder in sorted(p for p in root.iterdir() if p.is_dir()):
        lines += [f"[[{folder.name}]]", f"path = {folder}", "type = calendar"]
    lines += ["[locale]", "timeformat = %H:%M", "dateformat = %Y-%m-%d", "longdateformat = %Y-%m-%d",
              "datetimeformat = %Y-%m-%d %H:%M", "longdatetimeformat = %Y-%m-%d %H:%M", "firstweekday = 0",
              "[default]", "default_calendar = local",
              "[sqlite]", f"path = {Path(data_dir) / 'khal.db'}"]
    text = "\n".join(lines) + "\n"
    if not conf.exists() or conf.read_text() != text:
        conf.parent.mkdir(parents=True, exist_ok=True)
        conf.write_text(text)
    return conf


def khal(conf, *args):
    out = subprocess.run([khal_bin(), "-c", str(conf), *args], capture_output=True, text=True, timeout=30)
    if out.returncode != 0:
        raise RuntimeError((out.stderr.strip().splitlines() or ["khal failed"])[-1])
    return out.stdout


def events(conf, start="today", span="42d"):
    args = ["list"]
    for f in FIELDS:
        args += ["--json", f]
    found, seen = [], set()
    for line in khal(conf, *args, start, span).splitlines():
        line = line.strip()
        if not line.startswith("["):
            continue
        for e in json.loads(line):
            key = (e["uid"], e["start-date"])
            if key in seen:
                continue
            seen.add(key)
            found.append({"uid": e["uid"], "title": e["title"], "date": e["start-date"], "start": e["start-time"],
                          "end_date": e["end-date"], "end": e["end-time"], "all_day": e["all-day"] == "True",
                          "calendar": e["calendar"], "location": e["location"]})
    return found


def refresh(state_dir, conf, award=None):
    """Write calendar.json; award XP once for each meeting that is over."""
    path = Path(state_dir) / "calendar.json"
    try:
        old = json.loads(path.read_text())
    except (OSError, ValueError):
        old = {}
    # from the start of this month, so the month view has its past days too
    first = time.strftime("%Y-%m-01")
    found = events(conf, first, "70d")
    now = time.strftime("%Y-%m-%d %H:%M")
    counted = set(old.get("counted", []))
    known = {e["uid"] for e in old.get("events", [])}   # only meetings that were on the calendar before they ended count
    for e in found:
        key = e["uid"] + "@" + e["date"]
        if e["all_day"] or key in counted:
            continue
        if f"{e['end_date']} {e['end']}" <= now and e["date"] >= time.strftime("%Y-%m-%d", time.localtime(time.time() - 86400)):
            counted.add(key)
            if award and e["uid"] in known:
                award("meeting", "Meeting done: " + e["title"])
        elif f"{e['end_date']} {e['end']}" <= now:
            counted.add(key)     # older than yesterday: just remember it, no XP for the past
    out = {"updated": time.time(), "error": "", "events": found, "counted": sorted(counted)[-400:],
           "calendars": sorted({e["calendar"] for e in found} | {"local"})}
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(out, indent=1))
    tmp.replace(path)
    return out


def fail(state_dir, message):
    path = Path(state_dir) / "calendar.json"
    try:
        old = json.loads(path.read_text())
    except (OSError, ValueError):
        old = {"events": []}
    old["error"] = message
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(old, indent=1))
