"""The launcher's pickers: symbols (arrows, maths, money, box lines, Greek,
keys...) and kaomoji next to the emoji, the colours you keep, and what you
used last, so the ones you need come first.

picks.json in the state folder: {"emoji": [...], "symbol": [...],
"colours": [{"hex": "#rrggbb", "pinned": bool}]}, newest first.
"""
import json
import re
import unicodedata
from pathlib import Path

# (first, last, group): the group word is searchable too ("money", "box", "greek")
SYMBOL_RANGES = [   # the ones people reach for most come first
    (0x2190, 0x21FF, "arrow"), (0x00D7, 0x00D7, "maths"), (0x00F7, 0x00F7, "maths"), (0x2200, 0x22FF, "maths"),
    (0x20A0, 0x20C0, "money currency"), (0x2010, 0x2027, "punctuation"), (0x2030, 0x205E, "punctuation"),
    (0x2300, 0x23FF, "technical keys"), (0x0391, 0x03A9, "greek"), (0x03B1, 0x03C9, "greek"),
    (0x2600, 0x26FF, "misc"), (0x2700, 0x27BF, "dingbat"), (0x25A0, 0x25FF, "shape"),
    (0x00A1, 0x00BF, "latin"), (0x2070, 0x209C, "superscript subscript"), (0x2100, 0x214F, "letterlike"),
    (0x2150, 0x218B, "fraction roman number"), (0x2460, 0x24FF, "enclosed number letter"),
    (0x2500, 0x257F, "box line"), (0x2580, 0x259F, "block shade"),
    (0x27E0, 0x27FF, "maths arrow"), (0x2900, 0x297F, "arrow"), (0x2B00, 0x2BFF, "arrow shape"),
]
SKIP = ("VARIATION", "COMBINING", "TAG ")

KAOMOJI = [
    ("¯\\_(ツ)_/¯", "shrug whatever"), ("(╯°□°)╯︵ ┻━┻", "table flip angry"), ("┬─┬ノ( º _ ºノ)", "table back calm"),
    ("( ͡° ͜ʖ ͡°)", "lenny face"), ("ಠ_ಠ", "disapproval look"), ("(ノ◕ヮ◕)ノ*:･ﾟ✧", "sparkle happy magic"),
    ("(っ˘ڡ˘ς)", "yummy food"), ("( ˘▽˘)っ♨", "hot coffee tea"), ("(◕‿◕✿)", "cute happy flower"),
    ("ʕ•ᴥ•ʔ", "bear cute"), ("(=^･ω･^=)", "cat"), ("ᕕ( ᐛ )ᕗ", "walking happy go"), ("(ง'̀-'́)ง", "fight ready"),
    ("(；一_一)", "annoyed"), ("(T_T)", "cry sad"), ("(｡•́︿•̀｡)", "sad pout"), ("( ˘ω˘ )ｽﾔｧ", "sleep tired"),
    ("(⌐■_■)", "cool sunglasses"), ("ヽ(°〇°)ﾉ", "surprised shock"), ("(*^▽^*)", "happy joy"),
    ("♪(´▽｀)", "music sing happy"), ("(^_^)/", "hello wave hi"), ("(￣ー￣)ゞ", "salute ok"),
    ("(´・ω・`)", "meh sad"), ("(╥﹏╥)", "cry sob"), ("( •_•)>⌐■-■", "deal with it"), ("\\(^o^)/", "yay cheer"),
    ("(✿◠‿◠)", "smile flower"), ("(¬‿¬)", "smirk"), ("ಥ_ಥ", "cry tears"),
]


def symbol_list():
    """[{"c": char, "n": "name in small letters (group)"}], kaomoji at the end."""
    out, seen = [], set()
    for lo, hi, group in SYMBOL_RANGES:
        for cp in range(lo, hi + 1):
            ch = chr(cp)
            name = unicodedata.name(ch, "")
            if not name or ch in seen or any(w in name for w in SKIP) or unicodedata.category(ch).startswith(("C", "Z", "M")):
                continue
            seen.add(ch)
            out.append({"c": ch, "n": f"{name.lower()} ({group})"})
    out.extend({"c": face, "n": f"{words} (kaomoji)"} for face, words in KAOMOJI)
    return out


# ---------- what you used ----------

LIMITS = {"emoji": 24, "symbol": 24, "colours": 24}


def load(path):
    try:
        data = json.loads(Path(path).read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def save(path, data):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text(json.dumps(data, ensure_ascii=False, indent=1) + "\n")
    tmp.replace(path)


def used(data, kind, value):
    """The emoji or symbol goes to the front of its recent list."""
    recent = [v for v in data.get(kind, []) if v != value]
    data[kind] = ([value] + recent)[:LIMITS.get(kind, 24)]
    return data


HEX = re.compile(r"^#?([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$", re.I)


def norm_hex(text):
    """#rgb, rrggbb, #rrggbbaa... -> "#rrggbb" (alpha dropped), or None."""
    m = HEX.match(str(text).strip())
    if not m:
        return None
    h = m.group(1).lower()
    if len(h) == 3:
        h = "".join(c * 2 for c in h)
    return "#" + h[:6]


def keep_colour(data, hexcode, pin=False):
    """A colour joins the palette (at the front). Pinned ones stay past the limit."""
    hexcode = norm_hex(hexcode)
    if not hexcode:
        return data
    old = next((c for c in data.get("colours", []) if c.get("hex") == hexcode), None)
    pinned = pin or bool(old and old.get("pinned"))
    rest = [c for c in data.get("colours", []) if c.get("hex") != hexcode]
    colours = [{"hex": hexcode, "pinned": pinned}] + rest
    loose = [c for c in colours if not c.get("pinned")][:LIMITS["colours"]]
    data["colours"] = [c for c in colours if c.get("pinned") or c in loose]
    return data


def forget(data, kind, value):
    if kind == "colours":
        hexcode = norm_hex(value)
        data["colours"] = [c for c in data.get("colours", []) if c.get("hex") != hexcode]
    else:
        data[kind] = [v for v in data.get(kind, []) if v != value]
    return data


def unpin(data, hexcode):
    hexcode = norm_hex(hexcode)
    for c in data.get("colours", []):
        if c.get("hex") == hexcode:
            c["pinned"] = False
    return data
