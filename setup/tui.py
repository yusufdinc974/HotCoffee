"""The installer's screens: lists, checklists, a grid of cards and a page to read.

With a real terminal every screen is redrawn in place and driven by the keys
alone (arrows, Enter, Space, Esc). Without one (piped answers, a log) the same
questions become numbered prompts, so a script can answer them.
"""
import locale
import os
import re
import select
import shutil
import sys
from pathlib import Path

ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b\]8;;[^\x1b]*\x1b\\")
CLEAR = "\x1b[H\x1b[J"


def vlen(text):
    return len(ANSI.sub("", text))


def clip(text, width):
    """Cut a line with colours in it to `width` visible characters."""
    if vlen(text) <= width:
        return text
    out, seen, i = [], 0, 0
    while i < len(text) and seen < width - 1:
        m = ANSI.match(text, i)
        if m:
            out.append(m.group(0))
            i = m.end()
            continue
        out.append(text[i])
        seen += 1
        i += 1
    return "".join(out) + "…\x1b[0m"


def pad(text, width):
    return text + " " * max(0, width - vlen(text))


def hex_rgb(colour):
    h = colour.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def to256(r, g, b):
    if abs(r - g) < 10 and abs(g - b) < 10:
        return 16 if r < 8 else 231 if r > 248 else 232 + round((r - 8) / 247 * 24)
    return 16 + 36 * round(r / 255 * 5) + 6 * round(g / 255 * 5) + round(b / 255 * 5)


class Back(Exception):
    pass


class Quit(Exception):
    pass


class Opt:
    """One choice. `locked` ones are always ticked (needed); `group` starts a heading."""

    def __init__(self, value, label, hint="", group=None, locked=False):
        self.value, self.label, self.hint, self.group, self.locked = value, label, hint, group, locked


OTHER = object()


class UI:
    def __init__(self, stdin=None, stdout=None):
        self.stdin = stdin or sys.stdin
        self.out = stdout or sys.stdout
        term = os.environ.get("TERM", "dumb")
        out_tty = self.out.isatty()
        self.arrows = out_tty and self.stdin.isatty() and term != "dumb"
        self.colour = out_tty and term != "dumb" and not os.environ.get("NO_COLOR")
        self.truecolour = os.environ.get("COLORTERM", "") in ("truecolor", "24bit") or "kitty" in term or "direct" in term
        encoding = (getattr(self.out, "encoding", "") or locale.getpreferredencoding(False) or "").lower()
        self.unicode = "utf" in encoding and term != "linux"   # the plain console font lacks most of these
        self.accent, self.soft = "#2fbf8f", "#8fb3a6"
        self.name = "HotCoffee"
        self.title = "installer"
        self.badge = ""                  # e.g. "DRY RUN", shown in the header
        self.section = (0, "")
        self.sections = 1
        self.saved = None
        self.screen = False
        self.log = None                  # a file that gets every line said

    # ----- glyphs, colours -----
    def g(self, fancy, plain):
        return fancy if self.unicode else plain

    def fg(self, colour, text):
        if not self.colour:
            return text
        r, g, b = hex_rgb(colour)
        code = f"38;2;{r};{g};{b}" if self.truecolour else f"38;5;{to256(r, g, b)}"
        return f"\x1b[{code}m{text}\x1b[39m"

    def bg(self, colour, text):
        if not self.colour:
            return text
        r, g, b = hex_rgb(colour)
        code = f"48;2;{r};{g};{b}" if self.truecolour else f"48;5;{to256(r, g, b)}"
        return f"\x1b[{code}m{text}\x1b[49m"

    def bold(self, text):
        return f"\x1b[1m{text}\x1b[22m" if self.colour else text

    def dim(self, text):
        return f"\x1b[2m{text}\x1b[22m" if self.colour else text

    def inverse(self, text):
        return f"\x1b[7m{text}\x1b[27m" if self.colour else f"[{text}]"

    def good(self, text):
        return self.fg("#3fbf6f", text)

    def bad(self, text):
        return self.fg("#ff5f87", text)

    def warn(self, text):
        return self.fg("#e0a030", text)

    def swatch(self, colours, width=2):
        if not self.colour:
            return ""
        return "".join(self.bg(c, " " * width) for c in colours)

    def size(self):
        size = shutil.get_terminal_size((100, 30))
        return max(40, size.columns), max(12, size.lines)

    def short(self, text):
        home = str(Path.home())
        return text.replace(home, "~") if len(home) > 1 else text

    def say(self, text=""):
        text = self.short(text)
        self.out.write(text + "\n")
        self.out.flush()
        if self.log:
            try:
                self.log.write(ANSI.sub("", text) + "\n")
                self.log.flush()
            except OSError:
                pass

    # ----- the redrawn screen -----
    def enter(self):
        if not self.arrows or self.screen:
            return
        import termios
        import tty
        fd = self.stdin.fileno()
        self.saved = termios.tcgetattr(fd)
        tty.setcbreak(fd)   # keys arrive one by one; Ctrl+C still works
        self.out.write("\x1b[?1049h\x1b[?25l")
        self.out.flush()
        self.screen = True

    def leave(self):
        if not self.screen:
            return
        import termios
        termios.tcsetattr(self.stdin.fileno(), termios.TCSADRAIN, self.saved)
        self.out.write("\x1b[?25h\x1b[?1049l")
        self.out.flush()
        self.screen = False

    def key(self):
        fd = self.stdin.fileno()

        def more(timeout=0.05):
            return os.read(fd, 1) if select.select([fd], [], [], timeout)[0] else b""

        first = os.read(fd, 1)
        if not first:
            return "eof"
        if first == b"\x1b":
            second = more()
            if not second:
                return "esc"
            if second not in (b"[", b"O"):
                return ""
            code = b""
            while True:   # read up to the letter that ends the sequence, and no further
                byte = more()
                if not byte:
                    break
                code += byte
                if 0x40 <= byte[0] <= 0x7e:
                    break
            return {b"A": "up", b"B": "down", b"C": "right", b"D": "left", b"H": "home", b"F": "end", b"Z": "backtab",
                    b"1~": "home", b"4~": "end", b"5~": "pageup", b"6~": "pagedown", b"3~": "delete"}.get(code, "")
        return {b"\r": "enter", b"\n": "enter", b" ": "space", b"\t": "tab", b"\x7f": "esc", b"\x08": "esc",
                b"k": "up", b"j": "down", b"h": "left", b"l": "right", b"q": "quit", b"g": "home", b"G": "end",
                b"\x04": "quit", b"a": "all"}.get(first, first.decode("ascii", "ignore"))

    def header(self):
        cols, _ = self.size()
        index, name = self.section
        cup = self.g("☕ ", "")
        left = self.fg(self.accent, self.g("▍", "|")) + self.bold(self.fg(self.accent, cup + self.name)) + "  " + self.dim(self.title)
        if self.badge:
            left += "  " + self.inverse(self.warn(f" {self.badge} "))
        right = f"step {index} of {self.sections}  ·  {name}" if index else name
        gap = max(2, cols - 4 - vlen(left) - len(right))
        if not index:
            bar = ""
        elif self.unicode:
            bar = "".join(self.fg(self.accent, "━━") if i < index else self.dim("──") for i in range(self.sections))
        else:
            bar = "".join("==" if i < index else "--" for i in range(self.sections))
        return ["", "  " + left + " " * gap + self.dim(right), "  " + bar, ""]

    def footer(self, keys):
        return ["", "  " + self.dim("   ".join(keys))]

    def draw(self, lines):
        cols, _ = self.size()
        self.out.write(CLEAR + "\n".join(clip(line, cols - 1) for line in lines) + "\n")
        self.out.flush()

    def heading(self, title, subtitle):
        top = self.header() + ["  " + self.bold(title)]
        for line in ([subtitle] if isinstance(subtitle, str) and subtitle else subtitle or []):
            top.append("  " + self.dim(line))
        return top + [""]

    def ask_text(self, prompt, default=""):
        """One typed line."""
        was_screen = self.screen
        if was_screen:
            import termios
            termios.tcsetattr(self.stdin.fileno(), termios.TCSADRAIN, self.saved)
            self.out.write("\x1b[?25h")
        self.out.write(f"\n  {prompt}" + (f" [{default}]" if default else "") + ": ")
        self.out.flush()
        line = self.stdin.readline()
        if was_screen:
            import tty
            tty.setcbreak(self.stdin.fileno())
            self.out.write("\x1b[?25l")
        return line.strip() or default

    # ----- a list: pick one, or tick several -----
    def choose(self, title, options, default=None, *, multi=False, subtitle="", body=(), preview=None,
               other=None, eof_default=None):
        options = list(options)
        if other:
            options.append(Opt(OTHER, other))
        if multi:
            default = list(default or []) + [o.value for o in options if o.locked]
        if self.arrows:
            return self._choose_arrows(title, options, default, multi, subtitle, body, preview)
        return self._choose_numbers(title, options, default, multi, subtitle, body, eof_default)

    def _choose_arrows(self, title, options, default, multi, subtitle, body, preview):
        self.enter()
        values = [o.value for o in options]
        picked = set(v for v in default if v in values) if multi else set()
        cursor = values.index(default) if (not multi and default in values) else 0
        if not multi and default not in values and default is not None and OTHER in values:
            cursor = values.index(OTHER)   # a hand-typed value from last time
        width = min(34, max(len(o.label) for o in options))
        while True:
            cols, rows = self.size()
            lines, at, group = [], 0, None
            for i, opt in enumerate(options):
                if opt.group != group:
                    group = opt.group
                    if group:
                        if lines:
                            lines.append("")
                        lines.append("  " + self.bold(self.fg(self.soft, group)))
                here = i == cursor
                mark = self.fg(self.accent, self.g("❯", ">")) if here else " "
                box = ""
                if multi and opt.value is not OTHER:
                    if opt.locked:
                        box = self.dim(self.g("■", "[*]")) + " "
                    elif opt.value in picked:
                        box = self.fg(self.accent, self.g("■", "[x]")) + " "
                    else:
                        box = self.dim(self.g("□", "[ ]")) + " "
                label = opt.label.ljust(width)
                label = self.bold(self.fg(self.accent, label)) if here else label
                hint = opt.hint
                if hint and not ANSI.search(hint):
                    hint = self.dim(hint)
                if here:
                    at = len(lines)
                lines.append(f"  {mark} {box}{label}  {hint}")
            shown = preview(options[cursor].value) if preview else []
            top = self.heading(title, subtitle) + (["  " + line for line in body] + [""] if body else [])
            keys = [self.g("↑↓", "up/down") + " move"]
            if multi:
                keys += ["Space tick", "a all/none", "Enter done"]
            else:
                keys += ["Enter choose"]
            keys += ["Esc back", "q quit"]
            bottom = ([""] + ["  " + line for line in shown] if shown else []) + self.footer(keys)
            room = max(4, rows - len(top) - len(bottom) - 1)
            if len(lines) > room:   # a long list scrolls around the cursor
                start = min(max(0, at - room // 2), len(lines) - room)
                view = lines[start:start + room]
                if start > 0:
                    view[0] = "  " + self.dim(self.g("  ↑ more", "  ^ more"))
                if start + room < len(lines):
                    view[-1] = "  " + self.dim(self.g("  ↓ more", "  v more"))
                lines = view
            self.draw(top + lines + bottom)
            key = self.key()
            if key in ("up", "backtab"):
                cursor = (cursor - 1) % len(options)
            elif key in ("down", "tab"):
                cursor = (cursor + 1) % len(options)
            elif key == "home":
                cursor = 0
            elif key == "end":
                cursor = len(options) - 1
            elif key == "pageup":
                cursor = max(0, cursor - 8)
            elif key == "pagedown":
                cursor = min(len(options) - 1, cursor + 8)
            elif key.isdigit() and 1 <= int(key) <= len(options):
                cursor = int(key) - 1
            elif key == "space" and multi and options[cursor].value is not OTHER:
                if not options[cursor].locked:
                    picked ^= {options[cursor].value}
            elif key == "all" and multi:
                free = {o.value for o in options if o.value is not OTHER and not o.locked}
                locked = {o.value for o in options if o.locked}
                picked = locked if free <= picked else picked | free
            elif key in ("esc", "left"):
                raise Back()
            elif key in ("quit", "eof"):
                raise Quit()
            elif key in ("enter", "space", "right") and not (multi and key == "right"):
                value = options[cursor].value
                if value is OTHER:
                    typed = self.ask_text("Type it", "" if multi or default in values else str(default or ""))
                    if typed:
                        return typed
                    continue
                return [v for v in values if v in picked] if multi else value

    def _choose_numbers(self, title, options, default, multi, subtitle, body, eof_default):
        values = [o.value for o in options]
        self.say()
        index, name = self.section
        if index:
            self.say(self.dim(f"[{index}/{self.sections}] {name}"))
        self.say(self.bold(title))
        for line in ([subtitle] if isinstance(subtitle, str) and subtitle else subtitle or []):
            self.say("  " + self.dim(line))
        for line in body:
            self.say("  " + line)
        width = min(34, max(len(o.label) for o in options))
        group = None
        for i, opt in enumerate(options):
            if opt.group != group:
                group = opt.group
                if group:
                    self.say("  " + self.bold(group))
            lock = " (always)" if opt.locked else ""
            self.say(f"  {i + 1:>2}) {opt.label.ljust(width)}  {opt.hint}{lock}".rstrip())
        locked = [o.value for o in options if o.locked]
        if multi:
            shown = ",".join(str(values.index(v) + 1) for v in default if v in values and v not in locked) or "none"
            prompt = f'Numbers, e.g. "1,2", "all" or "none" [{shown}]: '
        else:
            shown = str(values.index(default) + 1) if default in values else str(default if default is not None else "")
            prompt = f"Choose [{shown}]: "
        for _ in range(3):
            self.out.write(prompt)
            self.out.flush()
            line = self.stdin.readline()
            if not line:   # the answers ran out: take the careful default
                self.say()
                if eof_default is None:
                    return [v for v in values if v in default] if multi else default
                return eof_default + [v for v in locked if v not in eof_default] if multi else eof_default
            text = line.strip()
            if not self.stdin.isatty():
                self.say(text)   # piped answers stay readable in a log
            if not text:
                return [v for v in values if v in default] if multi else default
            if text.lower() in ("q", "quit"):
                raise Quit()
            if text.lower() in ("b", "back"):
                raise Back()
            if multi:
                if text.lower() in ("none", "0", "-"):
                    return locked
                if text.lower() == "all":
                    return [v for v in values if v is not OTHER]
                parts = [p for p in re.split(r"[,\s]+", text) if p]
                if all(p.isdigit() and 1 <= int(p) <= len(options) for p in parts):
                    chosen = {values[int(p) - 1] for p in parts} | set(locked)
                    return [v for v in values if v in chosen and v is not OTHER]
                by_name = [o.value for o in options if o.locked or str(o.value) in parts
                           or o.label.lower() in [p.lower() for p in parts]]
                if len(by_name) > len(locked):
                    return by_name
            else:
                if text.isdigit() and 1 <= int(text) <= len(options):
                    value = values[int(text) - 1]
                    if value is OTHER:
                        return self.ask_text("Type it") or default
                    return value
                for opt in options:
                    if opt.value is not OTHER and text.lower() in (str(opt.value).lower(), opt.label.lower()):
                        return opt.value
                if OTHER in values and re.fullmatch(r"[\w.+-]+", text):
                    return text   # typed straight in
            self.say("  Please type one of the numbers.")
        return default

    # ----- a grid of cards, moved through with all four arrows -----
    def grid(self, title, options, default, card, *, subtitle="", preview=None, card_width=26, eof_default=None):
        """`card(opt, here) -> [lines]`, every card the same height. Returns the chosen value."""
        if not self.arrows:
            return self._choose_numbers(title, options, default, False, subtitle, (), eof_default)
        self.enter()
        values = [o.value for o in options]
        cursor = values.index(default) if default in values else 0
        while True:
            cols, rows = self.size()
            per_row = max(1, min(4, (cols - 4) // (card_width + 2)))
            top = self.heading(title, subtitle)
            lines = []
            for start in range(0, len(options), per_row):
                cards = [card(options[i], i == cursor) for i in range(start, min(start + per_row, len(options)))]
                for r in range(len(cards[0])):
                    lines.append("  " + "  ".join(pad(c[r], card_width) for c in cards))
            shown = preview(options[cursor].value) if preview else []
            keys = [self.g("↑↓←→", "arrows") + " move", "Enter choose", "Esc back", "q quit"]
            bottom = ([""] + ["  " + line for line in shown] if shown else []) + self.footer(keys)
            room = max(4, rows - len(top) - len(bottom) - 1)
            if len(lines) > room:   # scroll by whole rows of cards, keeping the chosen one in view
                card_h = len(lines) // ((len(options) + per_row - 1) // per_row)
                fit = max(1, room // card_h)
                first = max(0, min(cursor // per_row - (fit - 1) // 2, (len(lines) // card_h) - fit))
                lines = lines[first * card_h:(first + fit) * card_h]
            self.draw(top + lines + bottom)
            key = self.key()
            row, col = divmod(cursor, per_row)
            if key == "left" and col > 0:
                cursor -= 1
            elif key == "right" and cursor + 1 < len(options) and col + 1 < per_row:
                cursor += 1
            elif key == "up" and row > 0:
                cursor -= per_row
            elif key == "down":
                cursor = min(len(options) - 1, cursor + per_row) if cursor + per_row < len(options) or \
                    (len(options) - 1) // per_row > row else cursor
            elif key == "tab":
                cursor = (cursor + 1) % len(options)
            elif key == "backtab":
                cursor = (cursor - 1) % len(options)
            elif key == "home":
                cursor = 0
            elif key == "end":
                cursor = len(options) - 1
            elif key.isdigit() and 1 <= int(key) <= len(options):
                cursor = int(key) - 1
            elif key in ("enter", "space"):
                return options[cursor].value
            elif key == "esc":
                raise Back()
            elif key in ("quit", "eof"):
                raise Quit()

    # ----- a page to read, with buttons under it -----
    def page(self, title, lines, buttons, default=None, *, subtitle="", eof_default=None, marks=()):
        """Scroll through `lines` with the arrows; ←→ or Tab pick a button, Enter presses it.
        `buttons` is [(value, label)]. Returns the value."""
        values = [b[0] for b in buttons]
        chosen = values.index(default) if default in values else 0
        if not self.arrows:
            self.say()
            self.say(self.bold(title))
            for line in lines:
                self.say("  " + line)
            options = [Opt(v, label) for v, label in buttons]
            return self._choose_numbers("", options, values[chosen], False, "", (), eof_default)
        self.enter()
        offset = 0
        while True:
            cols, rows = self.size()
            top = self.heading(title, subtitle)
            row = "  " + "   ".join(
                self.inverse(self.bold(f"  {label}  ")) if i == chosen else self.dim("[") + f" {label} " + self.dim("]")
                for i, (_, label) in enumerate(buttons))
            keys = [self.g("↑↓", "up/down") + " scroll", "PgUp/PgDn page"] + (["Tab next part"] if marks else []) + \
                [self.g("←→", "left/right") + " button", "Enter press", "Esc back"]
            bottom = ["", row] + self.footer(keys)
            room = max(4, rows - len(top) - len(bottom) - 1)
            most = max(0, len(lines) - room)
            offset = max(0, min(offset, most))
            view = ["  " + line for line in lines[offset:offset + room]]
            if most:
                where = f"{offset + 1}-{min(len(lines), offset + room)} of {len(lines)} lines"
                view += [""] * (room - len(view))
                view[-1] = "  " + self.dim(self.g("  ↓ more below · ", "  more below - ") + where) if offset < most \
                    else "  " + self.dim("  end · " + where)
            self.draw(top + view + bottom)
            key = self.key()
            if key == "up":
                offset -= 1
            elif key == "down":
                offset += 1
            elif key == "pageup":
                offset -= room - 2
            elif key == "pagedown" or key == "space":
                offset += room - 2
            elif key == "home":
                offset = 0
            elif key == "end":
                offset = most
            elif key == "tab" and marks:
                offset = next((m for m in marks if m > offset), offset if offset >= most else most)
            elif key == "backtab" and marks:
                offset = next((m for m in reversed(marks) if m < offset), 0)
            elif key in ("left", "backtab"):
                chosen = (chosen - 1) % len(buttons)
            elif key in ("right", "tab"):
                chosen = (chosen + 1) % len(buttons)
            elif key == "enter":
                return values[chosen]
            elif key == "esc":
                raise Back()
            elif key in ("quit", "eof"):
                raise Quit()
