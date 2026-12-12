"""Apps follow the theme: GTK 3 and 4 (through adw-gtk3 and libadwaita's
named colours), Qt (through qt6ct) and light or dark for everything that
asks the desktop.

A file of yours is never lost: one that HotCoffee did not write is kept
next to it as `<name>.hotcoffee-backup` before the first change, and
`uninstall.sh` puts it back."""
import re
import shutil
import subprocess
from pathlib import Path

MARK = "HotCoffee: made from the theme"
BACKUP = ".hotcoffee-backup"


def hex_rgb(colour):
    c = colour.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    ra, rb = hex_rgb(a), hex_rgb(b)
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(ra, rb))


def light(colour):
    r, g, b = hex_rgb(colour)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b > 150


def palette(theme):
    """The few colours every toolkit needs, from a HotCoffee theme."""
    dark = theme.get("mode", "dark") == "dark"
    paper = theme.get("paper", theme["surface"])
    ink = theme.get("ink", theme["text"])
    # Text on the window: the theme's ink on light themes, its text colour on dark ones
    fg = ink if not dark else theme["text"]
    window = paper
    view = mix(paper, "#ffffff" if not dark else "#000000", 0.35)
    accent = theme["accent"]
    return {
        "dark": dark,
        "window": window, "fg": fg, "view": view,
        "header": theme.get("title", mix(paper, accent, 0.2)),
        "header_fg": ink if light(theme.get("title", paper)) else "#ffffff",
        "card": mix(window, fg, 0.04), "border": mix(window, fg, 0.35),
        "accent": accent, "accent_fg": ink if light(accent) else "#ffffff",
        "accent_text": mix(accent, fg, 0.25) if not dark else mix(accent, "#ffffff", 0.25),
        "muted": theme.get("muted", mix(fg, window, 0.4)),
        "red": theme["needs"], "green": theme["done"], "blue": theme.get("working", accent),
    }


def gtk_css(theme):
    p = palette(theme)
    names = {
        "accent_bg_color": p["accent"], "accent_fg_color": p["accent_fg"], "accent_color": p["accent_text"],
        "window_bg_color": p["window"], "window_fg_color": p["fg"],
        "view_bg_color": p["view"], "view_fg_color": p["fg"],
        "headerbar_bg_color": p["header"], "headerbar_fg_color": p["header_fg"],
        "headerbar_backdrop_color": p["window"],
        "sidebar_bg_color": p["card"], "sidebar_fg_color": p["fg"],
        "card_bg_color": p["card"], "card_fg_color": p["fg"],
        "dialog_bg_color": p["window"], "dialog_fg_color": p["fg"],
        "popover_bg_color": p["view"], "popover_fg_color": p["fg"],
        "destructive_bg_color": p["red"], "success_bg_color": p["green"],
        "error_color": p["red"], "success_color": p["green"],
    }
    lines = ["/* %s (%s). Changing the theme rewrites it. */" % (MARK, theme.get("id", ""))]
    lines += ["@define-color %s %s;" % (k, v) for k, v in names.items()]
    return "\n".join(lines) + "\n"


QT_ROLES = ["WindowText", "Button", "Light", "Midlight", "Dark", "Mid", "Text", "BrightText", "ButtonText", "Base",
            "Window", "Shadow", "Highlight", "HighlightedText", "Link", "LinkVisited", "AlternateBase", "NoRole",
            "ToolTipBase", "ToolTipText", "PlaceholderText"]


def qt_colors(theme):
    p = palette(theme)
    role = {
        "WindowText": p["fg"], "Button": p["card"], "Light": mix(p["window"], "#ffffff", 0.5),
        "Midlight": mix(p["window"], "#ffffff", 0.25), "Dark": p["border"], "Mid": mix(p["window"], p["fg"], 0.2),
        "Text": p["fg"], "BrightText": "#ffffff", "ButtonText": p["fg"], "Base": p["view"], "Window": p["window"],
        "Shadow": "#000000", "Highlight": p["accent"], "HighlightedText": p["accent_fg"], "Link": p["accent_text"],
        "LinkVisited": p["muted"], "AlternateBase": p["card"], "NoRole": p["window"], "ToolTipBase": p["view"],
        "ToolTipText": p["fg"], "PlaceholderText": p["muted"],
    }
    argb = lambda c: "#ff" + c.lstrip("#")
    active = ", ".join(argb(role[r]) for r in QT_ROLES)
    faded = {**role, **{k: mix(role[k], p["window"], 0.5) for k in ("WindowText", "Text", "ButtonText")}}
    disabled = ", ".join(argb(faded[r]) for r in QT_ROLES)
    return "# %s\n[ColorScheme]\nactive_colors=%s\ndisabled_colors=%s\ninactive_colors=%s\n" % (MARK, active, disabled, active)


def write_ours(path, text):
    """Write a generated file; keep the owner's own file once, as a backup."""
    path.parent.mkdir(parents=True, exist_ok=True)
    if path.exists() and MARK not in path.read_text(errors="replace"):
        backup = path.with_name(path.name + BACKUP)
        if not backup.exists():
            shutil.copy2(path, backup)
    path.write_text(text)


def set_ini(text, section, values):
    """Set keys in one [section] of an ini file's text, keeping everything else."""
    lines = text.splitlines()
    out, inside, done = [], False, set()
    for line in lines:
        head = re.match(r"\s*\[(.+)\]\s*$", line)
        if head:
            if inside:
                out += ["%s=%s" % (k, v) for k, v in values.items() if k not in done]
                done.update(values)
            inside = head.group(1) == section
        elif inside:
            key = line.split("=", 1)[0].strip()
            if key in values:
                out.append("%s=%s" % (key, values[key]))
                done.add(key)
                continue
        out.append(line)
    if inside:
        out += ["%s=%s" % (k, v) for k, v in values.items() if k not in done]
        done.update(values)
    if not done:
        out += ([""] if out else []) + ["[%s]" % section] + ["%s=%s" % (k, v) for k, v in values.items()]
    return "\n".join(out) + "\n"


def apply(theme, config_dir, desktop=True):
    """Write the GTK and Qt files; with `desktop`, also tell the running desktop (gsettings)."""
    css = gtk_css(theme)
    for version in ("gtk-3.0", "gtk-4.0"):
        write_ours(config_dir / version / "gtk.css", css)

    qt = config_dir / "qt6ct"
    scheme = qt / "colors" / "hotcoffee.conf"
    write_ours(scheme, qt_colors(theme))
    conf = qt / "qt6ct.conf"
    old = conf.read_text() if conf.exists() else ""
    if old and not conf.with_name(conf.name + BACKUP).exists() and MARK not in old:
        shutil.copy2(conf, conf.with_name(conf.name + BACKUP))
    new = set_ini(old, "Appearance", {"custom_palette": "true", "color_scheme_path": str(scheme),
                                      "style": "Fusion", "standard_dialogs": "default"})
    if MARK not in new:
        new = "# %s: the palette lines\n" % MARK + new
    conf.write_text(new)

    if desktop and shutil.which("gsettings"):
        dark = theme.get("mode", "dark") == "dark"
        iface = "org.gnome.desktop.interface"
        subprocess.run(["gsettings", "set", iface, "color-scheme", "prefer-dark" if dark else "prefer-light"],
                       capture_output=True)
        if Path("/usr/share/themes/adw-gtk3").is_dir():
            subprocess.run(["gsettings", "set", iface, "gtk-theme", "adw-gtk3-dark" if dark else "adw-gtk3"],
                           capture_output=True)
