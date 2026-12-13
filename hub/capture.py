"""Capture: screenshots (and drawing on them), copying the text in a part of
the screen, picking a colour, recording the screen, and the emoji list for
the launcher. The command lines are built here, so they can be tested
without a screen."""
import json
import os
import shutil
import signal
import subprocess
import time
import unicodedata
from pathlib import Path


def folder_setting(home, value, fallback):
    """A folder from Settings: "~/x" or an absolute path; empty means the fallback."""
    value = (value or "").strip()
    if not value:
        return fallback
    path = Path(value).expanduser() if not value.startswith("~/") else home / value[2:]
    return path if path.is_absolute() else home / path


def shots_folder(home, settings=None):
    cap = (settings or {}).get("capture", {})
    return folder_setting(home, cap.get("shots"), home / "Pictures" / "Screenshots")


def videos_folder(home, settings=None):
    cap = (settings or {}).get("capture", {})
    return folder_setting(home, cap.get("videos"), home / "Videos" / "Recordings")


def stamp():
    return time.strftime("%Y-%m-%d_%H-%M-%S")


def satty_command(source, target):
    """Draw on a picture: Enter saves and copies, Escape leaves it as it was."""
    return ["satty", "--filename", str(source), "--output-filename", str(target),
            "--copy-command", "wl-copy", "--early-exit", "--initial-tool", "arrow",
            "--corner-radius", "0", "--actions-on-enter", "save-to-file,save-to-clipboard,exit",
            "--disable-notifications"]


def after_shot_script():
    """Runs detached after a screenshot: a notice with two buttons, and what they do.
    $1 is the file, $2 the command line tool (for drawing)."""
    return ('a=$(notify-send -a Screenshot -i "$1" -A draw="Draw on it" -A open=Open '
            '"Screenshot saved" "It is copied too.  ${1##*/}")\n'
            'case "$a" in draw) "$2" shot draw "$1" ;; open) xdg-open "$1" ;; esac')


def ocr_langs(available):
    """English plus the other installed languages (not the script detector)."""
    langs = [l for l in available if l not in ("osd", "equ", "snum")]
    return "+".join(sorted(langs, key=lambda l: l != "eng")) or "eng"


def tesseract_langs():
    out = subprocess.run(["tesseract", "--list-langs"], capture_output=True, text=True).stdout
    return ocr_langs([l.strip() for l in out.splitlines()[1:] if l.strip()])


def clean_text(text):
    """Tesseract's page text: drop empty runs of lines and the form feed at the end."""
    lines = [l.rstrip() for l in text.replace("\f", "").splitlines()]
    out, blank = [], False
    for l in lines:
        if l == "":
            if out and not blank:
                out.append("")
            blank = True
        else:
            out.append(l)
            blank = False
    return "\n".join(out).strip()


# ---------- recording ----------

SOUNDS = {"none": None, "desktop": "default_output", "mic": "default_input",
          "both": "default_output|default_input"}      # "|" mixes the two into one track
QUALITY = {"medium": "medium", "high": "high", "best": "very_high"}


def record_command(target, monitor=None, region=None, audio=True, sound=None, fps=60, quality="high", cursor=True):
    """gpu-screen-recorder for a whole monitor or a slurp region (WxH+X+Y).
    sound: none | desktop | mic | both; without it, audio=True means desktop."""
    cmd = ["gpu-screen-recorder"]
    if region:
        cmd += ["-w", "region", "-region", region]
    else:
        cmd += ["-w", monitor or "screen"]
    cmd += ["-f", str(int(fps)), "-c", "mp4", "-k", "h264", "-q", QUALITY.get(quality, "high"),
            "-cursor", "yes" if cursor else "no", "-fallback-cpu-encoding", "yes"]
    device = SOUNDS.get(sound) if sound else ("default_output" if audio else None)
    if device:
        cmd += ["-a", device]
    return cmd + ["-o", str(target)]


def window_region(window):
    """The focused window from `hyprctl activewindow -j`, in slurp's "X,Y WxH" form."""
    try:
        (x, y), (w, h) = window["at"], window["size"]
    except (KeyError, TypeError, ValueError):
        return None
    return "%d,%d %dx%d" % (x, y, w, h) if w > 0 and h > 0 else None


PICTURES = (".png", ".jpg", ".jpeg", ".webp")
VIDEOS = (".mp4", ".mkv", ".webm")


def recent(shots, videos, thumbs, limit=12, make_thumb=None):
    """The newest screenshots and recordings, newest first, for the Capture window.
    A recording gets a still from its first second (made once, by make_thumb)."""
    found = []
    for folder, kinds, kind in ((shots, PICTURES, "shot"), (videos, VIDEOS, "video")):
        try:
            for path in folder.iterdir():
                if path.suffix.lower() in kinds and path.is_file():
                    found.append((path.stat().st_mtime, kind, path))
        except OSError:
            continue
    out = []
    for when, kind, path in sorted(found, reverse=True)[:limit]:
        thumb = str(path)
        if kind == "video":
            still = thumbs / (path.stem + ".jpg")
            if not still.exists() and make_thumb:
                make_thumb(path, still)
            thumb = str(still) if still.exists() else ""
        out.append({"file": str(path), "name": path.name, "kind": kind, "when": int(when), "thumb": thumb})
    return out


def thumb_command(video, still):
    return ["ffmpeg", "-loglevel", "error", "-y", "-ss", "0.5", "-i", str(video), "-frames:v", "1",
            "-vf", "scale=320:-2", str(still)]


def slurp_to_region(geometry):
    """slurp says "X,Y WxH"; gpu-screen-recorder wants "WxH+X+Y"."""
    pos, size = geometry.strip().split(" ")
    x, y = pos.split(",")
    return "%s+%s+%s" % (size, x, y)


def record_state(state_dir):
    try:
        data = json.loads((state_dir / "record.json").read_text())
    except (OSError, ValueError):
        return {"on": False}
    pid = data.get("pid") or 0
    try:
        alive = pid and b"gpu-screen-recorder" in Path("/proc/%d/cmdline" % pid).read_bytes()
    except OSError:
        alive = False
    return {**data, "on": bool(alive)} if alive else {"on": False, "file": data.get("file", "")}


def stop_recording(state_dir):
    """Stop the way gpu-screen-recorder wants: SIGINT, then it writes the file."""
    now = record_state(state_dir)
    if not now["on"]:
        return None
    os.kill(now["pid"], signal.SIGINT)
    for _ in range(50):
        if not record_state(state_dir)["on"]:
            break
        time.sleep(0.1)
    (state_dir / "record.json").write_text(json.dumps({"on": False, "file": now.get("file", "")}) + "\n")
    return now.get("file")


# ---------- emoji, for the launcher ----------

EMOJI_RANGES = [(0x1F300, 0x1F5FF), (0x1F600, 0x1F64F), (0x1F680, 0x1F6FF), (0x1F900, 0x1F9FF),
                (0x1FA70, 0x1FAFF), (0x2600, 0x26FF), (0x2700, 0x27BF), (0x1F1E6, 0x1F1FF)]
SKIP_WORDS = ("TAG ", "VARIATION", "SKIN TONE", "REGIONAL INDICATOR", "COMBINING")


# Everyday words Unicode names leave out: searching "coffee" should find the hot beverage.
EMOJI_WORDS = {
    "☕": "coffee tea", "🍵": "tea matcha", "🧋": "boba bubble tea", "😂": "lol laugh", "🤣": "lol laugh rofl",
    "😊": "happy", "🙂": "happy ok", "😢": "sad cry", "😭": "sad cry sob", "😡": "angry mad", "🤔": "think hmm",
    "😴": "sleep tired", "🥱": "tired bored", "😍": "love heart eyes", "🥰": "love", "😘": "kiss love",
    "😎": "cool", "🤯": "mind blown", "😱": "scared scream", "🙄": "eye roll", "😅": "phew nervous",
    "👍": "yes ok like good", "👎": "no dislike bad", "👏": "clap bravo", "🙏": "please thanks pray",
    "💪": "strong muscle", "👋": "hi hello bye wave", "🎉": "party celebrate tada", "🥳": "party birthday",
    "🔥": "fire lit hot", "✨": "sparkle magic shiny", "💯": "hundred perfect", "✅": "done check yes",
    "❌": "no wrong cross", "⚠": "warning", "🐛": "bug", "🚀": "launch ship rocket", "💡": "idea",
    "📌": "pin", "📝": "note memo write", "🔒": "lock secure", "🔑": "key password",
    "📅": "calendar date", "🗓": "calendar", "💻": "laptop computer code", "🖥": "computer desktop",
    "🐱": "cat", "🐈": "cat", "🐶": "dog", "🐕": "dog", "🍕": "pizza food", "🍔": "burger food",
    "🍺": "beer drink", "🍷": "wine drink", "🎂": "cake birthday", "🌧": "rain weather", "☀": "sun weather",
    "🌙": "moon night", "❤": "heart love red", "💔": "heartbreak sad", "💀": "dead lol",
    "👀": "eyes look watching", "🤝": "deal handshake", "🫠": "melting", "🎮": "game controller gaming",
    "🎵": "music note", "🎧": "music headphones", "📷": "camera photo", "✈": "plane travel flight",
}


def emoji_list():
    """Every single-character emoji Python knows, with its name in small letters
    (plus everyday words for the common ones)."""
    out = []
    for lo, hi in EMOJI_RANGES:
        for cp in range(lo, hi + 1):
            ch = chr(cp)
            name = unicodedata.name(ch, "")
            if not name or unicodedata.category(ch) != "So" or any(w in name for w in SKIP_WORDS):
                continue
            extra = EMOJI_WORDS.get(ch)
            out.append({"c": ch, "n": name.lower() + (f" ({', '.join(extra.split())})" if extra else "")})
    return out


def have(*tools):
    return all(shutil.which(t) for t in tools)
