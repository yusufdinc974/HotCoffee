"""Places to work: Code, Web and Godot layouts, Godot project facts, the
reading shelf and quick notes. Plain helpers for `hotcoffee`; every outside
program is optional and looked up on PATH.

HOTCOFFEE_HOME moves the home folder that is searched (for tests), and
HOTCOFFEE_DRY_RUN=1 makes a layout print what it would start instead.
"""
import json
import os
import re
import shlex
import shutil
import subprocess
import time
from pathlib import Path


def home():
    return Path(os.environ.get("HOTCOFFEE_HOME") or Path.home())


def dry():
    return os.environ.get("HOTCOFFEE_DRY_RUN") == "1"


# ---------- Godot ----------

GODOT_BINARIES = ["godot", "godot4", "godot-mono", "godot-bin"]


def godot_binary():
    return next((b for b in GODOT_BINARIES if shutil.which(b)), "")


def godot_info(folder):
    """{name, version, main_scene, icon} from a project.godot, or None when the folder has none."""
    folder = Path(folder)
    file = folder / "project.godot"
    try:
        text = file.read_text(errors="replace")
    except OSError:
        return None
    values, section = {}, ""
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            section = line[1:-1]
        elif "=" in line and not line.startswith(";"):
            key, _, value = line.partition("=")
            values[f"{section}/{key.strip()}"] = value.strip()

    def text_of(key):
        value = values.get(key, "")
        match = re.fullmatch(r'"(.*)"', value)
        return match.group(1) if match else value

    features = re.findall(r'"([^"]*)"', values.get("application/config/features", ""))
    version = next((f for f in features if re.fullmatch(r"\d+(\.\d+)*", f)), "")
    icon = text_of("application/config/icon")
    icon_path = ""
    if icon.startswith("res://"):
        candidate = folder / icon[len("res://"):]
        if candidate.is_file() and candidate.suffix.lower() in (".png", ".jpg", ".jpeg", ".webp"):
            icon_path = str(candidate)
    main = text_of("application/run/main_scene")
    return {
        "name": text_of("application/config/name") or folder.name,
        "version": version,
        "csharp": "C#" in features or any(folder.glob("*.csproj")),
        "main_scene": main[len("res://"):] if main.startswith("res://") else main,
        "icon": icon_path,
    }


# ---------- layouts ----------

EDITORS = ["code", "codium", "code-oss", "zed", "subl"]


def editor_command(settings, folder):
    chosen = str(settings.get("apps", {}).get("editor") or "")
    if chosen:
        return shlex.split(chosen) + [str(folder)]
    found = next((e for e in EDITORS if shutil.which(e)), "")
    if found:
        return [found, str(folder)]
    return []  # the terminal with $EDITOR is used instead


def clients():
    try:
        out = subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, text=True, timeout=2).stdout
        return json.loads(out)
    except (OSError, subprocess.SubprocessError, ValueError):
        return []


def hypr(lua):
    subprocess.run(["hyprctl", "dispatch", lua], capture_output=True, timeout=3)


def plan(kind, folder, settings, terminal_command):
    """[(what, command)] in the order they open; the first one takes the big side."""
    folder = Path(folder).expanduser()
    shell_here = f"cd {shlex.quote(str(folder))} && exec \"${{SHELL:-sh}}\""
    terminal = ("terminal", terminal_command(shell_here))
    if kind == "code":
        editor = editor_command(settings, folder)
        if not editor:
            editor = terminal_command(f"cd {shlex.quote(str(folder))} && exec ${{EDITOR:-nvim}} .")
        return [("editor", editor), terminal, terminal]
    if kind == "godot":
        binary = godot_binary()
        if not binary:
            raise SystemExit("Godot is not installed: sudo pacman -S godot")
        return [("godot", [binary, "--editor", "--path", str(folder)]), terminal]
    if kind == "web":
        browser = shlex.split(str(settings.get("apps", {}).get("browser") or "firefox"))
        return [("browser", browser), terminal]
    raise SystemExit(f"No layout called {kind!r}. There are: code, web, godot.")


def open_layout(kind, folder, settings, terminal_command, spawn):
    """Open the layout on an empty workspace: each window waits for the one before it,
    so the first one gets the big side."""
    steps = plan(kind, folder, settings, terminal_command)
    if dry():
        for what, command in steps:
            print(f"dry run, would open {what}: {shlex.join(command)}")
        return
    hypr('hl.dsp.focus({ workspace = "empty" })')
    time.sleep(0.2)
    for what, command in steps:
        before = len(clients())
        spawn(command)
        for _ in range(60):          # up to 12 s for a slow editor
            time.sleep(0.2)
            if len(clients()) > before:
                break


# ---------- reading ----------

READ_KINDS = {".pdf": "PDF", ".epub": "EPUB", ".cbz": "Comic", ".cbr": "Comic", ".djvu": "DjVu", ".mobi": "Mobi",
              ".fb2": "Book"}
READERS = {"PDF": ["sioyek", "zathura", "okular", "evince", "papers"], "DjVu": ["zathura", "okular", "evince"],
           "EPUB": ["foliate", "okular", "zathura"], "Mobi": ["foliate"], "Book": ["foliate"],
           "Comic": ["komikku", "zathura", "okular", "foliate"]}


def ao3_kind(path):
    """An AO3 work saved as HTML counts as a book; other web pages do not."""
    try:
        with open(path, "rb") as f:
            return "AO3" if b"Archive of Our Own" in f.read(4000) else None
    except OSError:
        return None


def read_folders(settings):
    folders = settings.get("read", {}).get("folders") or ["~/Books", "~/Documents", "~/Downloads"]
    if isinstance(folders, str):
        folders = [f.strip() for f in folders.split(",") if f.strip()]
    out = []
    for f in folders:
        p = Path(str(f).replace("~", str(home()), 1)) if str(f).startswith("~") else Path(f)
        if p.is_dir():
            out.append(p)
    return out


def shelf(settings, limit=40):
    """The newest books and papers in the reading folders, two levels deep."""
    found = []
    for root in read_folders(settings):
        for depth in ("*", "*/*", "*/*/*"):
            for p in root.glob(depth):
                kind = READ_KINDS.get(p.suffix.lower()) or (ao3_kind(p) if p.suffix.lower() == ".html" else None)
                if kind and p.is_file():
                    try:
                        st = p.stat()
                    except OSError:
                        continue
                    found.append({"name": p.stem.replace("_", " "), "path": str(p), "kind": kind,
                                  "folder": p.parent.name, "mtime": int(max(st.st_mtime, st.st_atime)),
                                  "size": st.st_size})
    seen, out = set(), []
    for item in sorted(found, key=lambda i: -i["mtime"]):
        if item["path"] not in seen:
            seen.add(item["path"])
            out.append(item)
    return out[:limit]


def reader_for(path, settings):
    chosen = str(settings.get("read", {}).get("app") or "")
    if chosen:
        return shlex.split(chosen)
    kind = READ_KINDS.get(Path(path).suffix.lower(), "")
    found = next((r for r in READERS.get(kind, []) if shutil.which(r)), "")
    return [found] if found else ["xdg-open"]


# ---------- notes ----------

def notes_folder(settings):
    folder = settings.get("notes", {}).get("folder") or "~/Notes"
    return Path(str(folder).replace("~", str(home()), 1)) if str(folder).startswith("~") else Path(folder)


def add_note(text, settings, now=None):
    """Append a note to Inbox.md in the notes folder, under a time stamp. Returns the file."""
    text = text.strip()
    if not text:
        raise SystemExit("The note is empty.")
    folder = notes_folder(settings)
    folder.mkdir(parents=True, exist_ok=True)
    inbox = folder / "Inbox.md"
    stamp = time.strftime("%Y-%m-%d %H:%M", time.localtime(now))
    fresh = not inbox.exists() or inbox.stat().st_size == 0
    with open(inbox, "a") as f:
        if fresh:
            f.write("# Inbox\n")
        f.write(f"\n## {stamp}\n\n{text}\n")
    return inbox


def recent_notes(settings, limit=5):
    """The last notes in Inbox.md, newest first: [{when, text}]."""
    inbox = notes_folder(settings) / "Inbox.md"
    try:
        body = inbox.read_text(errors="replace")
    except OSError:
        return []
    parts = re.split(r"^## (.+)$", body, flags=re.M)
    notes = [{"when": parts[i].strip(), "text": parts[i + 1].strip()} for i in range(1, len(parts) - 1, 2)]
    return list(reversed(notes))[:limit]
