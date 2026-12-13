"""Claude, Anthropic's desktop app, from Anthropic's own Linux package.

Anthropic publishes the app for Debian and Ubuntu as a signed apt repository.
Arch is not on their list, but the package is a plain Electron app, so we
take it from that repository, check it the way apt would (the signing key's
fingerprint, the signed Release file, the Packages list's sha256, the .deb's
sha256) and unpack it into your home folder, like Vesktop. No password, and
HotCoffee's update check sees new versions (the app does not update itself
on Linux).

Left out on purpose: the setuid chrome-sandbox (Arch lets programs make user
namespaces, which Chromium uses instead) and Cowork's virtual machine, which
needs system packages: `cowork_line()` gives the one command for that.
"""
import os
import re
import shutil
import subprocess
import tempfile
import urllib.request
from pathlib import Path

REPO = "https://downloads.claude.ai/claude-desktop"
SUITE = REPO + "/apt/stable"
FINGERPRINT = "31DDDE24DDFAB679F42D7BD2BAA929FF1A7ECACE"   # from code.claude.com/docs/en/desktop-linux
APP_ID = "com.anthropic.Claude"   # the window's app id under Wayland; the .desktop file must share it
ARCH = {"x86_64": "amd64", "aarch64": "arm64"}.get(os.uname().machine, "amd64")
COWORK_PACKAGES = ["qemu-system-x86", "edk2-ovmf", "virtiofsd"]


def target(places):
    return places.apps / "claude-desktop"


def installed_version(places):
    try:
        return (target(places) / "VERSION").read_text().strip()
    except OSError:
        return ""


def version_key(text):
    """Debian versions as far as this repository uses them: numbers with dots, maybe a ~ or - tail."""
    return [int(n) if n.isdigit() else n for n in re.split(r"[.~+-]", text)]


def get(url, timeout=60):
    request = urllib.request.Request(url, headers={"User-Agent": "hotcoffee"})
    with urllib.request.urlopen(request, timeout=timeout) as reply:
        return reply.read()


def verify_release(key, release, signature, workdir):
    """True when Release carries a good signature by the pinned key (gpg in a throwaway home)."""
    home = Path(workdir) / "gnupg"
    home.mkdir(mode=0o700, exist_ok=True)
    env = dict(os.environ, GNUPGHOME=str(home))
    (Path(workdir) / "key.asc").write_bytes(key)
    shown = subprocess.run(["gpg", "--batch", "--with-colons", "--show-keys", str(Path(workdir) / "key.asc")],
                           capture_output=True, text=True, env=env)
    prints = [l.split(":")[9] for l in shown.stdout.splitlines() if l.startswith("fpr:")]
    if not prints or prints[0] != FINGERPRINT:
        return False
    ring = Path(workdir) / "key.gpg"
    with open(ring, "wb") as out:
        subprocess.run(["gpg", "--batch", "--dearmor"], input=key, stdout=out, env=env, check=True)
    (Path(workdir) / "Release").write_bytes(release)
    (Path(workdir) / "Release.gpg").write_bytes(signature)
    checked = subprocess.run(["gpgv", "--keyring", str(ring), str(Path(workdir) / "Release.gpg"),
                              str(Path(workdir) / "Release")], capture_output=True, env=env)
    return checked.returncode == 0


def release_sha256(release, name):
    """The sha256 the Release file gives for one of its index files."""
    text = release.decode()
    block = text.split("SHA256:", 1)[1] if "SHA256:" in text else ""
    for line in block.splitlines()[1:]:
        if not line.startswith(" "):
            break
        parts = line.split()
        if len(parts) == 3 and parts[2] == name:
            return parts[0]
    return ""


def newest(packages):
    """(version, Filename, SHA256) of the newest claude-desktop in a Packages list."""
    best = None
    for stanza in packages.decode().split("\n\n"):
        fields = dict(re.findall(r"^([A-Za-z0-9-]+): (.*)$", stanza, re.M))
        if fields.get("Package") != "claude-desktop" or "Filename" not in fields:
            continue
        if best is None or version_key(fields["Version"]) > version_key(best[0]):
            best = (fields["Version"], fields["Filename"], fields.get("SHA256", ""))
    if not best:
        raise RuntimeError("Anthropic's package list has no claude-desktop")
    return best


def latest():
    """The newest version in Anthropic's repository, checked end to end: (version, url, sha256)."""
    import hashlib
    with tempfile.TemporaryDirectory() as work:
        release = get(SUITE + "/dists/stable/Release")
        if not verify_release(get(REPO + "/key.asc"), release, get(SUITE + "/dists/stable/Release.gpg"), work):
            raise RuntimeError("Anthropic's package list is not signed by their key; nothing was installed")
    index = f"main/binary-{ARCH}/Packages"
    packages = get(f"{SUITE}/dists/stable/{index}")
    if hashlib.sha256(packages).hexdigest() != release_sha256(release, index):
        raise RuntimeError("Anthropic's package list did not match its signed checksum")
    version, filename, digest = newest(packages)
    return version, f"{SUITE}/{filename}", digest


LAUNCHER = """#!/bin/sh
# Claude (Anthropic's desktop app), installed by HotCoffee. Under Wayland it runs
# as a Wayland window (sharp, on the GPU the desktop uses), not through XWayland.
# Extra Electron flags: one or more per line in ~/.config/claude-desktop-flags.conf.
app="{program}"
flags=""
conf="${{XDG_CONFIG_HOME:-$HOME/.config}}/claude-desktop-flags.conf"
[ -r "$conf" ] && flags=$(sed 's/#.*//' "$conf" | tr '\\n' ' ')
case " $flags $* " in
    *" --ozone-platform"*) ;;
    *) [ -n "$WAYLAND_DISPLAY" ] && flags="--ozone-platform=wayland --enable-wayland-ime $flags" ;;
esac
# shellcheck disable=SC2086
exec "$app" $flags "$@"
"""


def desktop_entry(launcher):
    return ("[Desktop Entry]\nName=Claude\nGenericName=AI assistant\n"
            "Comment=Anthropic's Claude app: chat, Cowork and Claude Code\n"
            f"Exec={launcher} %U\nIcon=claude-desktop\nType=Application\nTerminal=false\n"
            f"StartupWMClass={APP_ID}\nSingleMainWindow=true\nStartupNotify=true\n"
            "Categories=Utility;Development;\nKeywords=ai;chat;assistant;anthropic;claude;code;cowork;\n"
            "MimeType=x-scheme-handler/claude;\nActions=NewChat;NewCode;\n\n"
            f"[Desktop Action NewChat]\nName=New chat\nExec={launcher} claude://claude.ai/new\n\n"
            f"[Desktop Action NewCode]\nName=New Claude Code session\nExec={launcher} claude://code/new\n")


def unpack(deb, places, version):
    """Put the .deb's /usr/lib/claude-desktop in our apps folder, with icons, launcher and menu entry."""
    places.apps.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=places.apps) as temp:
        root = Path(temp)
        subprocess.run(["bsdtar", "-xf", str(deb), "-C", temp], check=True)
        data = next(root.glob("data.tar*"))
        payload = root / "payload"
        payload.mkdir()
        subprocess.run(["bsdtar", "-xf", str(data), "-C", str(payload)], check=True)
        program = payload / "usr/lib/claude-desktop"
        if not (program / "claude-desktop").exists():
            raise RuntimeError("the package does not hold usr/lib/claude-desktop/claude-desktop")
        sandbox = program / "chrome-sandbox"
        if sandbox.exists():          # cannot be setuid in a home folder; Chromium uses user namespaces instead
            sandbox.unlink()
        (program / "VERSION").write_text(version + "\n")
        old = target(places)
        if old.exists():
            shutil.rmtree(old)
        shutil.move(str(program), old)
        icons = places.data / "icons" / "hicolor"
        for icon in payload.glob("usr/share/icons/hicolor/*/apps/*"):
            dest = icons / icon.parent.parent.name / "apps" / ("claude-desktop" + icon.suffix)
            dest.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(icon, dest)
    places.bin.mkdir(parents=True, exist_ok=True)
    launcher = places.bin / "claude-desktop"
    launcher.write_text(LAUNCHER.format(program=target(places) / "claude-desktop"))
    launcher.chmod(0o755)
    desktop = places.data / "applications" / f"{APP_ID}.desktop"
    desktop.parent.mkdir(parents=True, exist_ok=True)
    desktop.write_text(desktop_entry(launcher))
    if shutil.which("update-desktop-database"):
        subprocess.run(["update-desktop-database", str(desktop.parent)], capture_output=True)
    if shutil.which("xdg-mime"):    # claude:// links (sign-in comes back through one)
        subprocess.run(["xdg-mime", "default", desktop.name, "x-scheme-handler/claude"], capture_output=True)


def install(places, say=print, fetch=None, force=False):
    """Install or update. Returns the version now installed."""
    version, url, digest = latest()
    have = installed_version(places)
    if have == version and not force:
        say(f"  Claude {version} is already the newest")
        return version
    deb = fetch(url, url.rsplit("/", 1)[1], digest, places, say)
    unpack(deb, places, version)
    say(f"  Claude {version} is in {target(places)}" + (f" (was {have})" if have else ""))
    return version


def update_entry(places):
    """For the update check: [{name, old, new}] when Anthropic has a newer app, else []."""
    have = installed_version(places)
    if not have:
        return []
    try:
        version = latest()[0]
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError):
        return []
    return [{"name": "Claude", "old": have, "new": version, "app": "claude"}] if version_key(version) > version_key(have) else []


def cowork_missing():
    from hub.apps import package_installed
    return [p for p in COWORK_PACKAGES if not package_installed(p)]


def cowork_line():
    """Cowork runs tasks in a small QEMU machine: the system steps it needs, as one line (or '' when set)."""
    steps = []
    missing = cowork_missing()
    if missing:
        steps.append("sudo pacman -S --needed " + " ".join(missing))
    # the app looks for Debian's paths
    if not Path("/usr/bin/virtiofsd").exists():
        steps.append("sudo ln -sf /usr/lib/virtiofsd /usr/bin/virtiofsd")
    if not Path("/usr/share/OVMF/OVMF_CODE_4M.fd").exists():
        steps.append("sudo ln -sf x64/OVMF_CODE.4m.fd /usr/share/edk2/OVMF_CODE_4M.fd"
                     " && sudo ln -sf x64/OVMF_VARS.4m.fd /usr/share/edk2/OVMF_VARS_4M.fd")
    try:
        groups = subprocess.run(["id", "-nG"], capture_output=True, text=True).stdout.split()
    except OSError:
        groups = []
    if "kvm" not in groups:
        steps.append('sudo usermod -aG kvm "$USER"')
    return " && ".join(steps)
