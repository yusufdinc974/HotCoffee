"""VPN through NetworkManager: WireGuard and OpenVPN (and any other VPN plugin
NetworkManager has), plus an optional hook for a provider's own app.

- Connections are NetworkManager's own: `nmcli connection import` adds a
  WireGuard .conf or an OpenVPN .ovpn file, `up`/`down` switch them.
- Proton VPN's Linux app makes NetworkManager connections too, so they show up
  here by themselves; the hook only adds "open the app".
- Mullvad runs its own daemon: with vpn.provider = mullvad, its `mullvad` CLI
  is asked and switched alongside.

Nothing here keeps secrets: NetworkManager stores them (and asks for them).
"""
import json
import shutil
import subprocess
from pathlib import Path

VPN_TYPES = ("vpn", "wireguard")
PROVIDERS = ("none", "mullvad", "proton")
PROTON_APPS = ("protonvpn-app", "protonvpn")


def run(cmd, timeout=20):
    try:
        done = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as e:
        return 1, "", str(e)
    return done.returncode, done.stdout, done.stderr


def split_terse(line):
    """nmcli -t fields: ':' separates, '\\:' is a colon inside a value."""
    out, cur, esc = [], "", False
    for ch in line:
        if esc:
            cur += ch
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == ":":
            out.append(cur)
            cur = ""
        else:
            cur += ch
    out.append(cur)
    return out


def parse_connections(text):
    """[{name, uuid, kind, active, device}] for VPN-like lines of
    `nmcli -t -f NAME,UUID,TYPE,ACTIVE,DEVICE connection show`."""
    out = []
    for line in text.splitlines():
        f = split_terse(line)
        if len(f) < 5 or f[2] not in VPN_TYPES:
            continue
        out.append({"name": f[0], "uuid": f[1], "kind": "wireguard" if f[2] == "wireguard" else "openvpn",
                    "type": f[2], "active": f[3] == "yes", "device": f[4]})
    return out


def connections():
    if not shutil.which("nmcli"):
        return []
    code, out, _ = run(["nmcli", "-t", "-f", "NAME,UUID,TYPE,ACTIVE,DEVICE", "connection", "show"])
    items = parse_connections(out) if code == 0 else []
    for c in items:   # an OpenVPN line is any VPN plugin: name the real one
        if c["type"] == "vpn":
            code, svc, _ = run(["nmcli", "-g", "vpn.service-type", "connection", "show", c["uuid"]])
            c["kind"] = (svc.strip().rsplit(".", 1)[-1] or "vpn") if code == 0 else "vpn"
    return items


def provider(settings):
    p = ((settings.get("vpn") or {}).get("provider") or "none").lower()
    return p if p in PROVIDERS else "none"


def mullvad_status():
    if not shutil.which("mullvad"):
        return {"installed": False, "connected": False}
    code, out, _ = run(["mullvad", "status", "--json"], timeout=8)
    try:
        data = json.loads(out) if code == 0 else {}
    except ValueError:
        data = {}
    state = (data.get("state") or "").lower()
    where = ""
    loc = (data.get("details") or {}).get("location") or {}
    if loc:
        where = ", ".join(x for x in (loc.get("city"), loc.get("country")) if x)
    return {"installed": True, "connected": state == "connected", "state": state or "unknown", "where": where}


def proton_app():
    return next((a for a in PROTON_APPS if shutil.which(a)), "")


def status(settings, state_dir=None):
    items = connections()
    p = provider(settings)
    out = {"connections": items, "active": [c for c in items if c["active"]], "provider": p,
           "openvpn_plugin": Path("/usr/lib/NetworkManager/VPN/nm-openvpn-service.name").exists(),
           "last": last(state_dir) if state_dir else ""}
    if p == "mullvad":
        out["mullvad"] = mullvad_status()
    elif p == "proton":
        out["proton_app"] = proton_app()
    out["on"] = bool(out["active"]) or bool(out.get("mullvad", {}).get("connected"))
    names = [c["name"] for c in out["active"]]
    if out.get("mullvad", {}).get("connected"):
        names.append("Mullvad" + (" · " + out["mullvad"]["where"] if out["mullvad"].get("where") else ""))
    out["label"] = ", ".join(names)
    return out


def kernel_modules_present():
    """False after a kernel update without a restart: new modules (WireGuard too) cannot load."""
    import os
    return Path("/usr/lib/modules", os.uname().release).is_dir()


# ---------- switching ----------

def last(state_dir):
    try:
        return json.loads((state_dir / "vpn.json").read_text()).get("last", "")
    except (OSError, ValueError, AttributeError):
        return ""


def remember(state_dir, name):
    state_dir.mkdir(parents=True, exist_ok=True)
    (state_dir / "vpn.json").write_text(json.dumps({"last": name}) + "\n")


def find(items, name):
    """By uuid, exact name, then a name that starts with it (case ignored)."""
    low = name.lower()
    for test in (lambda c: c["uuid"] == name, lambda c: c["name"] == name,
                 lambda c: c["name"].lower() == low, lambda c: c["name"].lower().startswith(low)):
        hit = [c for c in items if test(c)]
        if hit:
            return hit[0]
    return None


def up(settings, state_dir, name=""):
    """Switch one on: the named one, else the last used, else the first.
    With the Mullvad hook and no NetworkManager VPN named, Mullvad connects."""
    items = connections()
    target = find(items, name) if name else (find(items, last(state_dir)) if last(state_dir) else None) or (items[0] if items else None)
    if name.lower() == "mullvad" or (not target and provider(settings) == "mullvad"):
        code, _, err = run(["mullvad", "connect"])
        if code != 0:
            raise RuntimeError(err.strip() or "mullvad connect failed")
        remember(state_dir, "mullvad")
        return "Mullvad"
    if not target:
        raise RuntimeError("No VPN yet. Add one with: vpn import <file.conf or file.ovpn>")
    code, _, err = run(["nmcli", "connection", "up", "uuid", target["uuid"]], timeout=60)
    if code != 0:
        if "Operation not supported" in err and not kernel_modules_present():
            raise RuntimeError("The kernel was updated: restart the laptop once, then the VPN can start")
        raise RuntimeError(err.strip().splitlines()[-1] if err.strip() else "nmcli could not connect")
    remember(state_dir, target["name"])
    return target["name"]


def down(settings, name=""):
    """Switch off the named one, or every active one (and Mullvad)."""
    items = [c for c in connections() if c["active"]]
    if name and name.lower() != "mullvad":
        hit = find(items, name)
        items = [hit] if hit else []
    stopped = []
    for c in items:
        if run(["nmcli", "connection", "down", "uuid", c["uuid"]])[0] == 0:
            stopped.append(c["name"])
    if (not name or name.lower() == "mullvad") and provider(settings) == "mullvad" and shutil.which("mullvad"):
        if mullvad_status().get("connected") and run(["mullvad", "disconnect"])[0] == 0:
            stopped.append("Mullvad")
    return stopped


def toggle(settings, state_dir):
    now = status(settings)
    if now["on"]:
        return "off", down(settings)
    return "on", [up(settings, state_dir)]


def import_file(path):
    """A WireGuard .conf or an OpenVPN .ovpn becomes a NetworkManager connection."""
    p = Path(path).expanduser()
    if not p.is_file():
        raise RuntimeError("No such file: %s" % p)
    kind = "wireguard" if p.suffix.lower() == ".conf" else "openvpn" if p.suffix.lower() == ".ovpn" else ""
    if not kind:
        raise RuntimeError("Give a WireGuard .conf or an OpenVPN .ovpn file")
    if kind == "openvpn" and not Path("/usr/lib/NetworkManager/VPN/nm-openvpn-service.name").exists():
        raise RuntimeError("OpenVPN needs NetworkManager's plugin first: sudo pacman -S networkmanager-openvpn")
    code, out, err = run(["nmcli", "connection", "import", "type", kind, "file", str(p)])
    if code != 0:
        raise RuntimeError(err.strip() or "nmcli could not import it")
    # WireGuard imports come up at once; leave that to the person
    if kind == "wireguard":
        run(["nmcli", "connection", "modify", p.stem, "connection.autoconnect", "no"])
        run(["nmcli", "connection", "down", p.stem])
    return out.strip()
