"""Helpers for the Media page: a player's play queue, and Cinema PiP."""
import json
import subprocess
from pathlib import Path

PLAYER_PATH = "/org/mpris/MediaPlayer2"
TRACKS = "org.mpris.MediaPlayer2.TrackList"


def busctl(*words):
    try:
        done = subprocess.run(["busctl", "--user", "--json=short", "--timeout=2"] + list(words),
                              capture_output=True, text=True, timeout=4)
        return json.loads(done.stdout) if done.returncode == 0 else None
    except (OSError, ValueError, subprocess.SubprocessError):
        return None


def queue(bus_name, limit=8):
    """What comes next in a player, if it tells (few do): [{title, artist}]. Else []."""
    if not bus_name.startswith("org.mpris.MediaPlayer2."):
        return []
    ids = (busctl("get-property", bus_name, PLAYER_PATH, TRACKS, "Tracks") or {}).get("data") or []
    if not ids:
        return []
    now = busctl("get-property", bus_name, PLAYER_PATH, "org.mpris.MediaPlayer2.Player", "Metadata")
    current = (((now or {}).get("data") or {}).get("mpris:trackid") or {}).get("data")
    if current in ids:   # only what comes after the song that is on
        ids = ids[ids.index(current) + 1:]
    ids = ids[:limit]
    if not ids:
        return []
    answer = busctl("call", bus_name, PLAYER_PATH, TRACKS, "GetTracksMetadata", "ao", str(len(ids)), *ids)
    found = []
    for row in ((answer or {}).get("data") or [[]])[0]:
        def value(key):
            data = (row.get(key) or {}).get("data")
            return ", ".join(data) if isinstance(data, list) else str(data or "")
        if value("xesam:title"):
            found.append({"title": value("xesam:title"), "artist": value("xesam:artist")})
    return found


# ---------- Cinema PiP ----------

def hypr(*words):
    try:
        return subprocess.run(["hyprctl"] + list(words), capture_output=True, text=True, timeout=2).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def dispatch(call):
    return hypr("dispatch", call)


def pip_box(monitor, settings):
    """Where the little window goes: [x, y, w, h], a 16:9 box in a corner of the monitor, clear of the bar."""
    scale = monitor.get("scale") or 1
    mw, mh = monitor["width"] / scale, monitor["height"] / scale
    if monitor.get("transform", 0) % 2 == 1:   # turned on its side
        mw, mh = mh, mw
    width = max(160, min(int(settings.get("width", 480)), int(mw * 0.6)))
    height = width * 9 // 16
    margin = int(settings.get("margin", 24))
    left, top, right, bottom = (list(monitor.get("reserved") or []) + [0, 0, 0, 0])[:4]
    corner = str(settings.get("corner", "bottom-right"))
    x = monitor.get("x", 0) + (left + margin if "left" in corner else mw - right - margin - width)
    y = monitor.get("y", 0) + (top + margin if "top" in corner else mh - bottom - margin - height)
    return [int(x), int(y), width, height]


def pip(settings, state_file):
    """Toggle Cinema PiP: the focused window becomes a small pinned window in a corner, on every
    workspace. Called again (from anywhere), the window goes back to how it was."""
    try:
        clients = {c.get("address"): c for c in json.loads(hypr("clients", "-j"))}
        monitors = json.loads(hypr("monitors", "-j"))
    except ValueError:
        return "Could not ask Hyprland."
    state_file = Path(state_file)
    try:
        saved = {a: s for a, s in json.loads(state_file.read_text()).items() if a in clients}   # closed ones are gone
    except (OSError, ValueError, AttributeError):
        saved = {}

    if saved:   # one picture at a time: put it back the way it was
        for address, before in saved.items():
            target = f'window = "address:{address}"'
            dispatch(f'hl.dsp.window.pin({{ action = "disable", {target} }})')
            if before.get("floating"):
                (x, y), (w, h) = before["at"], before["size"]
                dispatch(f"hl.dsp.window.resize({{ x = {w}, y = {h}, {target} }})")
                dispatch(f"hl.dsp.window.move({{ x = {x}, y = {y}, {target} }})")
            else:
                dispatch(f'hl.dsp.window.float({{ action = "disable", {target} }})')
        saved = {}
        message = "The window is back in place."
    else:
        try:
            window = json.loads(hypr("activewindow", "-j"))
        except ValueError:
            window = {}
        address = window.get("address")
        monitor = next((m for m in monitors if m.get("id") == window.get("monitor")), monitors[0] if monitors else None)
        if not address or not monitor:
            return "No window is focused."
        target = f'window = "address:{address}"'
        saved[address] = {"floating": bool(window.get("floating")), "at": window.get("at"), "size": window.get("size")}
        if window.get("fullscreen"):
            dispatch(f'hl.dsp.window.fullscreen({{ action = "disable", {target} }})')
        x, y, w, h = pip_box(monitor, settings)
        dispatch(f'hl.dsp.window.float({{ action = "enable", {target} }})')
        dispatch(f"hl.dsp.window.resize({{ x = {w}, y = {h}, {target} }})")
        dispatch(f"hl.dsp.window.move({{ x = {x}, y = {y}, {target} }})")
        dispatch(f'hl.dsp.window.pin({{ action = "enable", {target} }})')
        message = "The window is now a small picture in the corner."

    try:
        state_file.parent.mkdir(parents=True, exist_ok=True)
        state_file.write_text(json.dumps(saved))
    except OSError:
        pass
    return message
