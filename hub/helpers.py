"""The small background helpers every desktop needs, and that a bare Hyprland
does not start on its own:

- a polkit agent, so apps can ask for your password (hyprpolkitagent)
- idle: dim the screen, then turn it off, then suspend (hypridle)
- clipboard history (wl-paste --watch cliphist store), and keeping a copy
  alive after its app closes (wl-clip-persist)
- USB drives mounted with a notice (udiskie)

Each one is only started when it is installed, so nothing breaks before the
packages are there. Nothing here is stopped by name pattern: only by a pid we
know is ours, checked against /proc first.
"""
import json
import os
import shutil
import signal
import subprocess
from pathlib import Path

IDLE_DEFAULTS = {
    "enabled": True,
    "dim": 240,           # seconds idle before the screen dims (0: never)
    "off": 480,           # ... before the screen turns off
    "suspend": 1200,      # ... before the laptop sleeps
    "suspendOnAC": False, # plugged in: dim and turn off, but stay awake
}
DIM_TO = 15  # percent


def idle_settings(settings):
    return {**IDLE_DEFAULTS, **(settings.get("idle") or {})}


def hypridle_conf(settings, cli):
    """The hypridle config for these settings. The lock stays out of it unless
    the lock screen is switched on in Settings."""
    idle = idle_settings(settings)
    lock_on = (settings.get("lock") or {}).get("enabled", False)
    lock_on_sleep = lock_on and (settings.get("power") or {}).get("lockOnSuspend", False)
    out = ["# Written by %s helpers: change it with `%s set idle.dim 300` and friends." % (cli, cli), "",
           "general {",
           "    ignore_dbus_inhibit = false      # a playing video keeps the screen on",
           "    ignore_systemd_inhibit = false   # so does Keep awake",
           "    after_sleep_cmd = %s idle wake" % cli]
    if lock_on:
        out.append("    lock_cmd = %s lock" % cli)
    if lock_on_sleep:
        out.append("    before_sleep_cmd = %s lock" % cli)
    out += ["}", ""]
    steps = [("dim", "%s idle dim" % cli, "%s idle undim" % cli),
             ("off", "%s idle off" % cli, "%s idle on" % cli),
             ("suspend", "%s idle suspend" % cli, "")]
    for key, on_timeout, on_resume in steps:
        seconds = int(idle.get(key) or 0)
        if seconds <= 0:
            continue
        out += ["listener {", "    timeout = %d" % seconds, "    on-timeout = %s" % on_timeout]
        if on_resume:
            out.append("    on-resume = %s" % on_resume)
        out += ["}", ""]
    return "\n".join(out)


# ---------- processes: ours only ----------

def cmdline(pid):
    try:
        return Path("/proc/%d/cmdline" % pid).read_bytes().split(b"\0")
    except OSError:
        return []


def pids_of(name):
    """Pids of processes called exactly `name`, with their arguments."""
    out = subprocess.run(["pgrep", "-x", name], capture_output=True, text=True).stdout.split()
    return [(int(p), [a.decode(errors="replace") for a in cmdline(int(p))]) for p in out]


def stop_pid(pid, must_contain):
    """Stop a pid only if its command line still contains `must_contain`."""
    if any(must_contain in a.decode(errors="replace") for a in cmdline(pid)):
        try:
            os.kill(pid, signal.SIGTERM)
            return True
        except OSError:
            pass
    return False


def spawn(command):
    return subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                            stderr=subprocess.DEVNULL, start_new_session=True).pid


# ---------- each helper ----------

POLKIT_AGENTS = ["hyprpolkitagent", "polkit-gnome-authentication-agent-1", "polkit-kde-authentication-agent-1",
                 "lxpolkit", "polkit-mate-authentication-agent-1"]
POLKIT_BIN = Path("/usr/lib/hyprpolkitagent/hyprpolkitagent")


def polkit_installed():
    return POLKIT_BIN.exists() or bool(shutil.which("hyprpolkitagent"))


def polkit_running():
    return any(pids_of(name) for name in POLKIT_AGENTS)


def start_polkit():
    if not polkit_installed() or polkit_running():
        return
    # Started here, not as its systemd unit: the unit does not see the Wayland display and crashes
    spawn([str(POLKIT_BIN) if POLKIT_BIN.exists() else shutil.which("hyprpolkitagent")])


def start_idle(settings, state_dir, cli, restart=False):
    """Write the config and (re)start hypridle with it."""
    if not shutil.which("hypridle"):
        return
    conf = state_dir / "hypridle.conf"
    text = hypridle_conf(settings, cli)
    changed = not conf.exists() or conf.read_text() != text
    conf.write_text(text)
    ours = [pid for pid, args in pids_of("hypridle") if str(conf) in args]
    others = [pid for pid, args in pids_of("hypridle") if str(conf) not in args]
    if others:  # the user runs their own hypridle: leave it alone
        return
    if ours and (restart or changed):
        for pid in ours:
            stop_pid(pid, str(conf))
        ours = []
    if not ours and idle_settings(settings)["enabled"]:
        spawn(["hypridle", "-c", str(conf)])


def stop_idle(state_dir):
    conf = str(state_dir / "hypridle.conf")
    for pid, args in pids_of("hypridle"):
        if conf in args:
            stop_pid(pid, conf)


def clip_watchers():
    """The wl-paste watchers that feed cliphist, by type (text / image)."""
    found = {}
    for pid, args in pids_of("wl-paste"):
        if "--watch" in args and "cliphist" in args:
            found["image" if "image" in args else "text"] = pid
    return found


def start_clipboard(settings=None):
    """The wl-paste watchers that feed cliphist. Settings > Capture: clipboard.history
    off stops both, clipboard.images off keeps pictures out, clipboard.keep is how many."""
    if not (shutil.which("cliphist") and shutil.which("wl-paste")):
        return
    clip = (settings or {}).get("clipboard", {})
    from hub import clip as cliphelp
    cliphelp.write_config(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config", clip.get("keep", 500))
    have = clip_watchers()
    wanted = {"text": clip.get("history", True), "image": clip.get("history", True) and clip.get("images", True)}
    for kind, on in wanted.items():
        if on and kind not in have:
            spawn(["wl-paste", "--type", kind, "--watch", "cliphist", "store"])
        elif not on and kind in have:
            try:
                os.kill(have[kind], signal.SIGTERM)
            except OSError:
                pass
    if shutil.which("wl-clip-persist") and not pids_of("wl-clip-persist"):
        spawn(["wl-clip-persist", "--clipboard", "regular"])


def start_udiskie():
    if shutil.which("udiskie") and not pids_of("udiskie"):
        spawn(["udiskie", "--smart-tray", "--notify"])


def start_all(settings, state_dir, cli):
    state_dir.mkdir(parents=True, exist_ok=True)
    start_polkit()
    start_idle(settings, state_dir, cli)
    start_clipboard(settings)
    start_udiskie()
    # A new session: Keep awake starts off; the night light comes back if it was on
    if (state_dir / "awake.json").exists() and not awake_state(state_dir)["on"]:
        (state_dir / "awake.json").write_text(json.dumps({"on": False, "pid": 0}) + "\n")
    try:
        was = json.loads((state_dir / "night.json").read_text())
    except (OSError, ValueError):
        was = {}
    if was.get("on") and not night_state(state_dir)["on"] and shutil.which("hyprsunset"):
        set_night(state_dir, True, night_temperature(settings))


def status(settings, state_dir):
    conf = str(state_dir / "hypridle.conf")
    rows = [
        ("polkit", "Password prompts for apps", polkit_installed(), polkit_running(), "hyprpolkitagent"),
        ("idle", "Dim, screen off, sleep", bool(shutil.which("hypridle")),
         any(conf in args for _, args in pids_of("hypridle")), "hypridle"),
        ("clipboard", "Clipboard history", bool(shutil.which("cliphist")), "text" in clip_watchers(), "cliphist"),
        ("persist", "Copies outlive their app", bool(shutil.which("wl-clip-persist")),
         bool(pids_of("wl-clip-persist")), "wl-clip-persist"),
        ("usb", "USB drives mount with a notice", bool(shutil.which("udiskie")), bool(pids_of("udiskie")), "udiskie"),
    ]
    return [{"id": i, "what": w, "installed": inst, "running": run, "package": pkg}
            for i, w, inst, run, pkg in rows]


# ---------- the idle steps hypridle calls ----------

def on_ac():
    """True when plugged in (or on a desktop with no battery at all)."""
    base = Path("/sys/class/power_supply")
    mains, battery = [], False
    for dev in base.glob("*") if base.is_dir() else []:
        kind = (dev / "type").read_text().strip() if (dev / "type").exists() else ""
        if kind == "Mains":
            try:
                mains.append((dev / "online").read_text().strip() == "1")
            except OSError:
                pass
        elif kind == "Battery":
            battery = True
    return any(mains) or not battery


def brightness():
    """(current, max) from brightnessctl, or None."""
    if not shutil.which("brightnessctl"):
        return None
    try:
        cur = int(subprocess.run(["brightnessctl", "g"], capture_output=True, text=True).stdout)
        top = int(subprocess.run(["brightnessctl", "m"], capture_output=True, text=True).stdout)
        return cur, top
    except ValueError:
        return None


def dim(state_dir):
    """Dim to DIM_TO percent, never brighter than it already is. The old level
    is kept in dim.json, so undim only ever brings back what dim took."""
    now = brightness()
    if now and now[1] and now[0] * 100 > now[1] * DIM_TO:
        (state_dir / "dim.json").write_text(json.dumps({"level": now[0]}) + "\n")
        subprocess.run(["brightnessctl", "-q", "set", "%d%%" % DIM_TO])


def undim(state_dir):
    saved = state_dir / "dim.json"
    try:
        level = int(json.loads(saved.read_text())["level"])
    except (OSError, ValueError, KeyError, TypeError):
        return
    saved.unlink(missing_ok=True)
    if shutil.which("brightnessctl"):
        subprocess.run(["brightnessctl", "-q", "set", str(level)], capture_output=True)


def screen(on):
    subprocess.run(["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "%s" })' % ("on" if on else "off")],
                   capture_output=True)


def agents_busy(state_dir):
    """True while an agent is working (or waiting on you): sleep would cut it off."""
    try:
        data = json.loads((state_dir / "agents.json").read_text())
    except (OSError, ValueError):
        return False
    return any(s.get("state") in ("working", "needs") for s in data.get("sessions") or [])


def should_suspend(settings, state_dir):
    if awake_state(state_dir)["on"] or hold_state(state_dir)["on"]:
        return False
    if (settings.get("power") or {}).get("agentsKeepAwake", True) and agents_busy(state_dir):
        return False
    return idle_settings(settings)["suspendOnAC"] or not on_ac()


# ---------- keep awake, and the lock screen's hold ----------
# Each one is a systemd-inhibit in its own process group, remembered in a small
# json file: <name>.json = {"on": bool, "pid": int, "what": "idle"}.

def inhibit_state(state_dir, name):
    try:
        data = json.loads((state_dir / (name + ".json")).read_text())
    except (OSError, ValueError):
        return {"on": False}
    pid = data.get("pid") or 0
    alive = pid and any(b"systemd-inhibit" in a for a in cmdline(pid))
    return {"on": bool(alive), "pid": pid if alive else 0, "what": data.get("what", "idle") if alive else ""}


def set_inhibit(state_dir, name, on, what="idle", why="Keep awake is on"):
    state_dir.mkdir(parents=True, exist_ok=True)
    now = inhibit_state(state_dir, name)
    if now["on"] and (not on or now["what"] != what):
        try:  # the whole group: systemd-inhibit and its sleep
            if any(b"systemd-inhibit" in a for a in cmdline(now["pid"])):
                os.killpg(now["pid"], signal.SIGTERM)
        except OSError:
            pass
        now = {"on": False}
    if on and not now["on"]:
        if not shutil.which("systemd-inhibit"):
            raise RuntimeError("systemd-inhibit is missing")
        pid = spawn(["systemd-inhibit", "--what=" + what, "--who=HotCoffee",
                     "--why=" + why, "--mode=block", "sleep", "infinity"])
        (state_dir / (name + ".json")).write_text(json.dumps({"on": True, "pid": pid, "what": what}) + "\n")
        return {"on": True, "pid": pid, "what": what}   # /proc can lag a moment behind a fresh process
    if not on:
        (state_dir / (name + ".json")).write_text(json.dumps({"on": False, "pid": 0}) + "\n")
    return inhibit_state(state_dir, name)


def awake_state(state_dir):
    return inhibit_state(state_dir, "awake")


def set_awake(state_dir, on):
    return set_inhibit(state_dir, "awake", on, "idle", "Keep awake is on")


# While the screen is locked and agents work: no sleep (and, with the agents
# board showing, no dimming or screen off either).
HOLD_WHAT = ("sleep", "sleep:idle")


def hold_state(state_dir):
    return inhibit_state(state_dir, "hold")


def set_hold(state_dir, what):
    """what: "" lets go, "sleep" blocks sleep, "sleep:idle" also keeps the screen on."""
    if what and what not in HOLD_WHAT:
        raise RuntimeError("hold: one of " + ", ".join(HOLD_WHAT))
    return set_inhibit(state_dir, "hold", bool(what), what or "sleep", "Agents are working while the screen is locked")


# ---------- night light (hyprsunset) ----------

NIGHT_DEFAULT = 4000  # kelvin: warm, still easy to read


def night_temperature(settings):
    try:
        return max(1000, min(6500, int((settings.get("night") or {}).get("temperature", NIGHT_DEFAULT))))
    except (TypeError, ValueError):
        return NIGHT_DEFAULT


def night_state(state_dir):
    try:
        data = json.loads((state_dir / "night.json").read_text())
    except (OSError, ValueError):
        return {"on": False}
    pid = data.get("pid") or 0
    alive = pid and any(b"hyprsunset" in a for a in cmdline(pid))
    return {"on": bool(alive), "pid": pid if alive else 0, "temperature": data.get("temperature", 0)}


def set_night(state_dir, on, temperature):
    """Warm the screen with hyprsunset, or give the colours back."""
    state_dir.mkdir(parents=True, exist_ok=True)
    now = night_state(state_dir)
    if now["on"] and (not on or now.get("temperature") != temperature):
        stop_pid(now["pid"], "hyprsunset")
    if on and not (now["on"] and now.get("temperature") == temperature):
        if not shutil.which("hyprsunset"):
            raise RuntimeError("hyprsunset is missing: sudo pacman -S hyprsunset")
        pid = spawn(["hyprsunset", "-t", str(temperature)])
        (state_dir / "night.json").write_text(json.dumps({"on": True, "pid": pid, "temperature": temperature}) + "\n")
        return {"on": True, "pid": pid, "temperature": temperature}
    if not on:
        (state_dir / "night.json").write_text(json.dumps({"on": False, "pid": 0, "temperature": temperature}) + "\n")
        return {"on": False, "pid": 0, "temperature": temperature}
    return now
