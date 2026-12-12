"""The battery: its health, and a charge limit where the laptop allows one.

Many laptops let Linux stop charging at a set level
(/sys/class/power_supply/BAT*/charge_control_end_threshold). Writing it
needs root, so `limit_steps` prints a one-time udev rule that lets you set it
yourself; HotCoffee then puts your limit back at every login (some laptops
forget it at boot). Laptops without it get a soft limit instead: a notice to
unplug at your level (Settings > Battery), done by the shell.
"""
import glob
import os
from pathlib import Path

ROOT = Path(os.environ.get("HOTCOFFEE_POWER_SUPPLY", "/sys/class/power_supply"))
RULE = "/etc/udev/rules.d/90-hotcoffee-charge-limit.rules"


def battery_dir():
    found = sorted(glob.glob(str(ROOT / "BAT*")))
    return Path(found[0]) if found else None


def read(path, default=""):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return default


def number(path):
    try:
        return int(read(path, "x"))
    except ValueError:
        return None


def info():
    b = battery_dir()
    if not b:
        return {"present": False}
    full = number(b / "charge_full") or number(b / "energy_full")
    design = number(b / "charge_full_design") or number(b / "energy_full_design")
    end = b / "charge_control_end_threshold"
    start = b / "charge_control_start_threshold"
    volts = number(b / "voltage_now")
    amps = number(b / "current_now")
    watts = number(b / "power_now")
    if watts is None and volts and amps is not None:
        watts = volts * amps // 1_000_000
    return {
        "present": True, "name": b.name, "percent": number(b / "capacity"), "status": read(b / "status"),
        "health": round(100 * full / design) if full and design else None,
        "cycles": number(b / "cycle_count") or None,      # 0 means the firmware does not count
        "watts": round(watts / 1_000_000, 1) if watts else 0.0,
        "limit_supported": end.exists(), "limit_writable": os.access(end, os.W_OK),
        "limit": number(end) if end.exists() else None,
        "start": number(start) if start.exists() else None,
        "vendor": read("/sys/class/dmi/id/sys_vendor"), "model": read("/sys/class/dmi/id/product_name"),
    }


def set_limit(percent):
    """Stop charging at `percent` (50..100). The start threshold, where there is
    one, goes 5 below so the battery does not top up all the time."""
    b = battery_dir()
    percent = max(50, min(100, int(percent)))
    end = b / "charge_control_end_threshold" if b else None
    if not end or not end.exists():
        raise RuntimeError("This laptop's firmware has no charge limit. Settings > Battery has a soft one: a notice to unplug.")
    if not os.access(end, os.W_OK):
        raise PermissionError("\n".join(limit_steps()))
    start = b / "charge_control_start_threshold"
    if start.exists() and os.access(start, os.W_OK):
        # the start must stay below the end: lower it first when going down
        start.write_text(str(max(0, percent - 5)))
    end.write_text(str(percent))
    return percent


def limit_steps():
    rule = ('ACTION=="add|change", SUBSYSTEM=="power_supply", KERNEL=="BAT*", '
            'RUN+="/bin/chmod 666 /sys/class/power_supply/%k/charge_control_end_threshold '
            '/sys/class/power_supply/%k/charge_control_start_threshold"')
    return ["# Once: let your user set the charge limit (a udev rule)",
            "echo '%s' | sudo tee %s" % (rule, RULE),
            "sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=power_supply"]
