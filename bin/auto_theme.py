"""The Auto theme: a palette made from the wallpaper.

Only the standard library and GraphicsMagick (`gm`) are used. The picture is
shrunk to a few thousand pixels, measured in OKLCH (a colour space where
"lightness" and "hue" mean what the eye sees), and the same tokens every
theme file has are built from that:

  bg, surface   the wallpaper's main hue, very dark or very light
  text, muted   the same hue, pushed until they are easy to read
  accent        the most vivid colour in the picture, adjusted for contrast
  working, needs, done
                always blue-ish, pink/red-ish and green-ish, so the three
                agent states can never be confused; only how light and how
                saturated they are follows the wallpaper

Run `python3 bin/auto_theme.py picture.jpg ...` to print a contrast table.
"""
import math
import subprocess
import sys

SIZE = 48                 # the picture is measured at SIZE x SIZE pixels
VERSION = 5               # raise it when the recipe changes, so cached palettes are made again

# Fixed hues (OKLCH degrees). The states stay far apart whatever the wallpaper is.
HUE = {"working": 250, "needs": 8, "done": 150,
       "yellow": 95, "cyan": 205, "magenta": 325, "red": 27, "blue": 262}
NEEDS_AWAY = (30, 348)    # red or magenta-pink: where "needs" moves to when the accent itself sits on its hue

TEXT_CONTRAST = 7.0       # text on bg and on surface
MUTED_CONTRAST = 4.5      # aimed for; never under 3
STATE_CONTRAST = {"dark": 4.5, "light": 3.2}
ACCENT_CONTRAST = {"dark": 4.5, "light": 3.3}   # light themes in this repo sit near 3.4


# ---------- colour maths ----------

def _linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def _gamma(c):
    return 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055


def rgb(hex_colour):
    h = hex_colour.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def luminance(hex_colour):
    r, g, b = (_linear(c) for c in rgb(hex_colour))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    """WCAG contrast ratio of two hex colours, 1 to 21."""
    la, lb = luminance(a), luminance(b)
    return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)


def to_oklch(r, g, b):
    """sRGB 0-255 to (lightness 0-1, chroma, hue in degrees)."""
    r, g, b = _linear(r), _linear(g), _linear(b)
    l = (0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b) ** (1 / 3)
    m = (0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b) ** (1 / 3)
    s = (0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b) ** (1 / 3)
    L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
    A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
    B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    return L, math.hypot(A, B), math.degrees(math.atan2(B, A)) % 360


def _to_srgb(L, C, h):
    A, B = C * math.cos(math.radians(h)), C * math.sin(math.radians(h))
    l = (L + 0.3963377774 * A + 0.2158037573 * B) ** 3
    m = (L - 0.1055613458 * A - 0.0638541728 * B) ** 3
    s = (L - 0.0894841775 * A - 1.2914855480 * B) ** 3
    return (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)


def from_oklch(L, C, h):
    """OKLCH to a hex colour. A colour the screen cannot show loses chroma, never hue."""
    L = min(1.0, max(0.0, L))
    for _ in range(40):
        lin = _to_srgb(L, C, h)
        if all(-0.0005 <= c <= 1.0005 for c in lin):
            break
        C *= 0.93
    else:
        lin = _to_srgb(L, 0, h)
    return "#" + "".join(f"{round(255 * _gamma(min(1.0, max(0.0, c)))):02x}" for c in lin)


def hue_of(hex_colour):
    return to_oklch(*rgb(hex_colour))[2]


def hue_gap(a, b):
    """Degrees between two hues, 0 to 180."""
    d = abs(a - b) % 360
    return min(d, 360 - d)


def fit(L, C, h, against, target, step):
    """The colour (L, C, h), moved lighter (step > 0) or darker until it has
    `target` contrast against every colour in `against`. The best one found
    is returned when the target cannot be reached."""
    best, best_ratio = None, 0
    while 0.0 <= L <= 1.0:
        colour = from_oklch(L, C, h)
        ratio = min(contrast(colour, other) for other in against)
        if ratio > best_ratio:
            best, best_ratio = colour, ratio
        if ratio >= target:
            return colour
        L += step
    end = "#ffffff" if step > 0 else "#000000"
    if min(contrast(end, other) for other in against) > best_ratio:
        return end
    return best


# ---------- reading the picture ----------

def read_pixels(path):
    """The picture as a list of (r, g, b), or None when gm cannot read it."""
    try:
        raw = subprocess.run(
            ["gm", "convert", str(path) + "[0]", "-resize", f"{SIZE}x{SIZE}!", "-depth", "8", "rgb:-"],
            capture_output=True, timeout=30).stdout
    except (OSError, subprocess.TimeoutExpired):
        return None
    if len(raw) < SIZE * SIZE * 3:
        return None
    return [(raw[i], raw[i + 1], raw[i + 2]) for i in range(0, SIZE * SIZE * 3, 3)]


def _mean_hue(pairs):
    """Weighted mean of hues, the right way round the circle. pairs: (hue, weight)."""
    x = sum(w * math.cos(math.radians(h)) for h, w in pairs)
    y = sum(w * math.sin(math.radians(h)) for h, w in pairs)
    return math.degrees(math.atan2(y, x)) % 360


def measure(pixels):
    """What the palette needs to know about a picture."""
    lch = [to_oklch(*p) for p in pixels]
    count = len(lch)
    lightness = sum(p[0] for p in lch) / count
    chromas = sorted(p[1] for p in lch)
    vivid = chromas[int(count * 0.9)]                    # how colourful its colourful parts are
    coloured = [p for p in lch if p[1] > 0.025]
    if len(coloured) < count * 0.03:                     # a grey picture: no hue to follow
        return {"lightness": lightness, "vivid": 0.0, "grey": True,
                "base_hue": 275, "base_chroma": 0.0, "accent_hue": 275, "accent_chroma": 0.14}

    bins = [[] for _ in range(36)]                       # 10 degrees each
    for p in coloured:
        bins[int(p[2] // 10) % 36].append(p)

    # Main hue: the one that covers the most of the picture
    area = [sum(p[1] for p in b) for b in bins]
    smooth = [area[i - 1] + 2 * area[i] + area[(i + 1) % 36] for i in range(36)]
    top = max(range(36), key=lambda i: smooth[i])
    near = bins[top - 1] + bins[top] + bins[(top + 1) % 36]
    base_hue = _mean_hue([(p[2], p[1]) for p in near])
    base_chroma = sum(p[1] for p in near) / len(near)

    # Accent: the most vivid hue that is more than a few stray pixels
    def punch(b):
        if not b:
            return 0
        strongest = sorted((p[1] for p in b), reverse=True)[:max(1, len(b) // 4)]
        return (sum(strongest) / len(strongest)) * min(1.0, len(b) / (count * 0.02)) ** 0.5
    best = max(range(36), key=lambda i: punch(bins[i]))
    strongest = sorted(bins[best], key=lambda p: -p[1])[:max(1, len(bins[best]) // 4)]
    return {"lightness": lightness, "vivid": vivid, "grey": False,
            "base_hue": base_hue, "base_chroma": base_chroma,
            "accent_hue": _mean_hue([(p[2], p[1]) for p in strongest]),
            "accent_chroma": sum(p[1] for p in strongest) / len(strongest)}


# ---------- the palette ----------

def palette_from_pixels(pixels):
    m = measure(pixels)
    light = m["lightness"] > 0.66
    mode = "light" if light else "dark"
    hue = m["base_hue"]
    mood = min(1.0, m["vivid"] / 0.15)                   # 0 calm ... 1 loud
    depth = min(1.0, m["lightness"] / 0.66)              # 0 a black picture ... 1 a bright one
    tint = 0.0 if m["grey"] else min(1.0, m["base_chroma"] / 0.10)

    if light:
        bg = from_oklch(0.925, 0.012 + 0.03 * tint, hue)
        surface = from_oklch(0.972, 0.006 + 0.014 * tint, hue)
        text = fit(0.32, 0.03 + 0.04 * tint, hue, [bg, surface], TEXT_CONTRAST, -0.01)
        muted = fit(0.56, 0.02 + 0.05 * tint, hue, [bg, surface], MUTED_CONTRAST, -0.01)
    else:
        bg_l = 0.18 + 0.06 * depth
        bg = from_oklch(bg_l, 0.012 + 0.05 * tint, hue)
        surface = from_oklch(bg_l + 0.055, 0.014 + 0.058 * tint, hue)
        text = fit(0.94, 0.008 + 0.02 * tint, hue, [bg, surface], TEXT_CONTRAST, 0.01)
        muted = fit(0.74, 0.02 + 0.045 * tint, hue, [bg, surface], MUTED_CONTRAST, 0.01)

    step = -0.01 if light else 0.01
    grounds = [bg, surface]

    accent_chroma = max(0.15, min(0.26, m["accent_chroma"] * 1.2))
    accent = fit(0.60 if light else 0.72, accent_chroma, m["accent_hue"], grounds, ACCENT_CONTRAST[mode], step)

    # The states: fixed hues, with the wallpaper deciding how deep and how loud
    state_l = (0.60 - 0.04 * mood) if light else (0.71 + 0.06 * depth)
    state_c = 0.135 + 0.055 * mood
    hues = dict(HUE)
    if hue_gap(m["accent_hue"], hues["needs"]) < 28:     # the accent is pink or red too: "needs" steps to the other side of it
        hues["needs"] = max(NEEDS_AWAY, key=lambda h: hue_gap(m["accent_hue"], h))
    colour = {name: fit(state_l, state_c, h, grounds, STATE_CONTRAST[mode], step) for name, h in hues.items()}

    # The retro tokens: an ink outline, paper windows, pastel fills round the
    # picture's hues, a desk in its main colour, and a small screen
    ah = m["accent_hue"]
    fill_l, fill_c = (0.93, 0.055) if light else (0.32, 0.055)
    fills = [from_oklch(fill_l, fill_c, (h) % 360) for h in (hue, ah, ah + 72, ah + 144, ah + 216)]
    retro = {
        "ink": text, "paper": surface, "shadow": text if light else from_oklch(0.08, 0.01, hue),
        "title": from_oklch(0.85, 0.08, ah) if light else from_oklch(0.42, 0.07, ah),
        "fills": fills,
        "desk": from_oklch(0.72 if light else 0.30, 0.08 + 0.05 * tint, hue),
        "pattern": {"kind": "grid", "color": "#ffffff" if light else text, "alpha": 0.35 if light else 0.12, "size": 24},
        "screen": text if light else from_oklch(0.13, 0.02, hue),
        "screen_text": from_oklch(0.9, 0.09, ah),
    }

    return {
        "mode": mode, **retro,
        "bg": bg, "surface": surface, "text": text, "muted": muted, "accent": accent,
        "working": colour["working"], "needs": colour["needs"], "done": colour["done"],
        "terminal": {k: colour[k] for k in ("yellow", "cyan", "magenta", "red", "blue")},
    }


def generate(path):
    """The palette for one picture, or None when it cannot be read."""
    pixels = read_pixels(path)
    return palette_from_pixels(pixels) if pixels else None


# ---------- a table for people ----------

def report(palette):
    """The contrast numbers that matter, as a dict."""
    p = palette
    states = [hue_of(p[k]) for k in ("working", "needs", "done")]
    return {
        "text/bg": contrast(p["text"], p["bg"]), "text/surface": contrast(p["text"], p["surface"]),
        "muted/surface": contrast(p["muted"], p["surface"]), "accent/surface": contrast(p["accent"], p["surface"]),
        "working/surface": contrast(p["working"], p["surface"]), "needs/surface": contrast(p["needs"], p["surface"]),
        "done/surface": contrast(p["done"], p["surface"]),
        "hue gap": min(hue_gap(states[0], states[1]), hue_gap(states[1], states[2]), hue_gap(states[0], states[2])),
    }


if __name__ == "__main__":
    from pathlib import Path
    columns = ["text/bg", "text/surface", "muted/surface", "accent/surface",
               "working/surface", "needs/surface", "done/surface", "hue gap"]
    print("| wallpaper | mode | bg | surface | accent | " + " | ".join(columns) + " |")
    print("|" + "---|" * (len(columns) + 5))
    for name in sys.argv[1:]:
        made = generate(name)
        if not made:
            print(f"| {Path(name).name} | could not be read |")
            continue
        numbers = report(made)
        print(f"| {Path(name).name} | {made['mode']} | {made['bg']} | {made['surface']} | {made['accent']} | "
              + " | ".join(f"{numbers[c]:.0f}°" if c == "hue gap" else f"{numbers[c]:.1f}" for c in columns) + " |")
