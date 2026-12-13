"""Which graphics chip a game runs on. On a laptop with Intel graphics and an
NVIDIA card, the desktop stays on Intel (cool and quiet) and games are
started with NVIDIA's PRIME render offload, the same three variables the
`prime-run` script sets. Also reads what the NVIDIA card is doing
(`hotcoffee gpu`).
"""
import os
import re
import shutil
import subprocess
from pathlib import Path

OFFLOAD = {"__NV_PRIME_RENDER_OFFLOAD": "1", "__VK_LAYER_NV_optimus": "NVIDIA_only",
           "__GLX_VENDOR_LIBRARY_NAME": "nvidia"}


def nvidia_present(sys_root="/sys"):
    """The NVIDIA driver is loaded and has a card."""
    folder = Path(sys_root, "bus/pci/drivers/nvidia")
    try:
        return any(re.match(r"[0-9a-f]{4}:", p.name) for p in folder.iterdir())
    except OSError:
        return False


def choice(settings, present):
    """nvidia | intel, from games.gpu (auto: NVIDIA when there is one)."""
    want = (settings or {}).get("games", {}).get("gpu", "auto")
    if want == "intel" or not present:
        return "intel"
    return "nvidia"


def game_env(settings, present, base=None):
    """The environment a game starts with."""
    env = dict(base if base is not None else os.environ)
    if choice(settings, present) == "nvidia":
        env.update(OFFLOAD)
    return env


def steam_running(proc="/proc"):
    try:
        pids = os.listdir(proc)
    except OSError:
        return False
    for pid in pids:
        if pid.isdigit():
            try:
                if Path(proc, pid, "comm").read_text().strip() in ("steam", "steamwebhelper"):
                    return True
            except OSError:
                continue
    return False


def parse_smi(text):
    """`nvidia-smi --query-gpu=name,utilization.gpu,temperature.gpu,power.draw,memory.used
    --format=csv,noheader,nounits` -> dict."""
    line = text.strip().splitlines()[0] if text.strip() else ""
    parts = [p.strip() for p in line.split(",")]
    if len(parts) < 5:
        return {}

    def num(s):
        try:
            return round(float(s))
        except ValueError:
            return None
    return {"name": parts[0], "use": num(parts[1]), "temp": num(parts[2]), "watts": num(parts[3]), "memory": num(parts[4])}


def parse_apps(text):
    """The process table at the end of plain `nvidia-smi`: [{"pid", "type", "name"}]."""
    out = []
    for line in text.splitlines():
        m = re.match(r"\|\s+\d+\s+\S+\s+\S+\s+(\d+)\s+([CG+]+)\s+(.+?)\s+\S+MiB\s*\|", line)
        if m:
            out.append({"pid": int(m.group(1)), "type": m.group(2), "name": m.group(3).split("/")[-1]})
    return out


def status():
    present = nvidia_present()
    info = {"nvidia": present}
    if present and shutil.which("nvidia-smi"):
        q = subprocess.run(["nvidia-smi", "--query-gpu=name,utilization.gpu,temperature.gpu,power.draw,memory.used",
                            "--format=csv,noheader,nounits"], capture_output=True, text=True, timeout=5)
        info.update(parse_smi(q.stdout))
        apps = subprocess.run(["nvidia-smi"], capture_output=True, text=True, timeout=5)
        info["apps"] = [a for a in parse_apps(apps.stdout) if "Xwayland" not in a["name"]]
    return info
