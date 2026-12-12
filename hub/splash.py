"""The boot splash: a Plymouth theme drawn from the current HotCoffee theme.

A pixel-art coffee cup with rising steam on the theme's desk colour, a retro
panel under it whose blocks fill up as the laptop starts, and a password
screen for an encrypted disk. Every picture is drawn here (a tiny PNG writer,
no image library), into ~/.local/share/hotcoffee/plymouth/hotcoffee.

Installing it needs root, so the commands are printed for you to run
(`hotcoffee splash install`, `test`, `enable`, `disable`). Nothing here
touches /boot, /etc or the initramfs by itself.
"""
import os
import struct
import zlib
from pathlib import Path

NAME = "hotcoffee"
OUT = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "hotcoffee" / "plymouth" / NAME
SCALE = 8          # one art pixel is this many screen pixels

# The cup, 20 x 16. O ink outline, F cup fill, C coffee, H highlight, . empty
CUP = [
    "....................",
    "....................",
    "..OOOOOOOOOOOOOO....",
    "..OCCCCCCCCCCCCO....",
    "..OFFFFFFFFFFFFOOO..",
    "..OFHFFFFFFFFFFO.O..",
    "..OFHFFFFFFFFFFO..O.",
    "..OFHFFFFFFFFFFO..O.",
    "..OFFFFFFFFFFFFO..O.",
    "..OFFFFFFFFFFFFO.O..",
    "...OFFFFFFFFFFOOO...",
    "...OFFFFFFFFFFO.....",
    "....OOOOOOOOOO......",
    "OOOOOOOOOOOOOOOOOO..",
    ".OOOOOOOOOOOOOOOO...",
    "....................",
]
# Steam: three frames, 20 x 6, S a puff
STEAM = [
    ["......S.....S.......", ".....S.....S........", ".....S......S.......",
     "......S......S......", ".......S....S.......", "......S.....S......."],
    [".....S......S.......", "......S......S......", ".......S....S.......",
     "......S.....S.......", ".....S.....S........", ".....S......S......."],
    [".......S....S.......", "......S.....S.......", ".....S.....S........",
     ".....S......S.......", "......S......S......", ".......S....S......."],
]


def rgba(hex_colour, alpha=255):
    h = hex_colour.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def png(path, width, height, pixel):
    """Write an RGBA PNG; pixel(x, y) gives (r, g, b, a)."""
    rows = bytearray()
    for y in range(height):
        rows.append(0)
        for x in range(width):
            rows.extend(pixel(x, y))

    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xffffffff)
    data = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + chunk(b"IEND", b""))
    Path(path).write_bytes(data)


def art(path, grid, colours, scale=SCALE):
    h, w = len(grid), len(grid[0])
    clear = (0, 0, 0, 0)
    png(path, w * scale, h * scale, lambda x, y: colours.get(grid[y // scale][x // scale], clear))


def box(path, width, height, fill, ink, shadow, drop=4, line=2, title=None, title_h=0):
    """A retro panel: flat fill, ink outline, a hard shadow down and right,
    and optionally a title bar with three ruled stripes."""
    W, H = width + drop, height + drop
    clear = (0, 0, 0, 0)

    def pixel(x, y):
        inside = x < width and y < height
        if not inside:
            return shadow if x >= drop and y >= drop else clear
        if x < line or y < line or x >= width - line or y >= height - line:
            return ink
        if title is not None and y < title_h:
            if y >= title_h - line:
                return ink
            mid = title_h // 2
            if 14 <= x < width - 14 and y in (mid - 4, mid, mid + 4):
                return ink
            return title
        return fill
    png(path, W, H, pixel)


def tokens_of(theme):
    t = theme
    ink = t.get("ink") or t.get("text") or "#222222"
    return {
        "desk": t.get("desk") or t.get("bg") or "#d9ccff", "ink": ink, "paper": t.get("paper") or t.get("surface") or "#ffffff",
        "shadow": t.get("shadow") or ink, "title": t.get("title") or t.get("accent") or "#d9ccff",
        "accent": t.get("accent") or "#a98bff", "screen": t.get("screen") or "#1d1730",
        "screen_text": t.get("screen_text") or "#c8ffe0", "fill": (t.get("fills") or ["#fff1c9"])[1 % len(t.get("fills") or [1])],
        "name": t.get("name") or "HotCoffee",
    }


SCRIPT = r"""// HotCoffee boot splash, made by `hotcoffee splash build` from the theme %(name)s.
Window.SetBackgroundTopColor(%(desk_f)s);
Window.SetBackgroundBottomColor(%(desk_f)s);

W = Window.GetWidth(); H = Window.GetHeight();
cx = Window.GetX() + W / 2; cy = Window.GetY() + H / 2;

cup.image = Image("cup.png");
cup.sprite = Sprite(cup.image);
cup.sprite.SetPosition(cx - cup.image.GetWidth() / 2, cy - cup.image.GetHeight() - 30, 2);

for (i = 0; i < 3; i++) steam[i] = Image("steam" + i + ".png");
puff = Sprite(steam[0]);
puff.SetPosition(cx - cup.image.GetWidth() / 2, cy - cup.image.GetHeight() - 30 - steam[0].GetHeight(), 2);

panel.image = Image("panel.png");
panel.sprite = Sprite(panel.image);
px = cx - panel.image.GetWidth() / 2; py = cy + 10;
panel.sprite.SetPosition(px, py, 2);

title = Image.Text("hotcoffee", %(ink_f)s);
tsprite = Sprite(title);
tsprite.SetPosition(cx - title.GetWidth() / 2, py + 5, 4);
tback = Sprite(Image("titleback.png"));
tback.SetPosition(cx - title.GetWidth() / 2 - 8, py + 2, 3);

on = Image("block_on.png"); off = Image("block_off.png");
BLOCKS = %(blocks)d;
for (i = 0; i < BLOCKS; i++) {
    block[i] = Sprite(off);
    block[i].SetPosition(px + 18 + i * (on.GetWidth() + 4), py + 44, 3);
}

frame = 0; tick = 0;
fun refresh() {
    tick++;
    if (tick %% 12 == 0) { frame = (frame + 1) %% 3; puff.SetImage(steam[frame]); }
}
Plymouth.SetRefreshFunction(refresh);

fun progress(duration, fraction) {
    lit = Math.Int(fraction * BLOCKS + 0.5);
    for (i = 0; i < BLOCKS; i++) {
        if (i < lit) block[i].SetImage(on);
        else block[i].SetImage(off);
    }
}
Plymouth.SetBootProgressFunction(progress);

// ---------- an encrypted disk's password ----------
dialog.box = Sprite(Image("screen.png"));
dialog.box.SetOpacity(0);
fun show_password(prompt, bullets) {
    dialog.box.SetPosition(px, py + 100, 5);
    dialog.box.SetOpacity(1);
    text = Image.Text(prompt + "  " + bullets_text(bullets), %(screen_text_f)s);
    if (!dialog.text) dialog.text = Sprite();
    dialog.text.SetImage(text);
    dialog.text.SetPosition(px + 16, py + 116, 6);
    dialog.text.SetOpacity(1);
}
fun bullets_text(n) { s = ""; for (i = 0; i < n && i < 24; i++) s = s + "*"; return s; }
fun hide_password() { dialog.box.SetOpacity(0); if (dialog.text) dialog.text.SetOpacity(0); }
Plymouth.SetDisplayPasswordFunction(show_password);
Plymouth.SetDisplayNormalFunction(hide_password);

// ---------- one line of news under the panel ----------
fun message(text) {
    m = Image.Text(text, %(ink_f)s);
    if (!msg) msg = Sprite();
    msg.SetImage(m);
    msg.SetPosition(cx - m.GetWidth() / 2, py + panel.image.GetHeight() + 24, 4);
}
Plymouth.SetMessageFunction(message);
mode = Plymouth.GetMode();
if (mode == "shutdown" || mode == "reboot") message("see you soon");
"""

BLOCKS = 16
BLOCK_W, BLOCK_H = 16, 22


def build(theme, out=OUT):
    """Draw the theme into `out`. Returns the folder."""
    c = tokens_of(theme)
    out.mkdir(parents=True, exist_ok=True)
    ink, paper, accent = rgba(c["ink"]), rgba(c["paper"]), rgba(c["accent"])
    art(out / "cup.png", CUP, {"O": ink, "F": paper, "C": ink, "H": rgba(c["fill"])})
    for i, frame in enumerate(STEAM):
        art(out / ("steam%d.png" % i), frame, {"S": rgba(c["paper"], 200)})
    width = 18 * 2 + BLOCKS * BLOCK_W + (BLOCKS - 1) * 4
    box(out / "panel.png", width, 84, paper, ink, rgba(c["shadow"]), title=rgba(c["title"]), title_h=28)
    box(out / "titleback.png", 120, 22, rgba(c["title"]), rgba(c["title"]), (0, 0, 0, 0), drop=0, line=0)
    box(out / "block_on.png", BLOCK_W, BLOCK_H, accent, ink, (0, 0, 0, 0), drop=0, line=2)
    box(out / "block_off.png", BLOCK_W, BLOCK_H, paper, ink, (0, 0, 0, 0), drop=0, line=2)
    box(out / "screen.png", width, 48, rgba(c["screen"]), ink, rgba(c["shadow"]))

    def colour_f(hex_colour):   # plymouth wants 0..1 floats, three of them
        r, g, b, _ = rgba(hex_colour)
        return "%.3f, %.3f, %.3f" % (r / 255, g / 255, b / 255)
    (out / (NAME + ".script")).write_text(SCRIPT % {
        "name": c["name"], "desk_f": colour_f(c["desk"]), "ink_f": colour_f(c["ink"]),
        "screen_text_f": colour_f(c["screen_text"]), "blocks": BLOCKS})
    (out / (NAME + ".plymouth")).write_text(
        "[Plymouth Theme]\nName=HotCoffee\nDescription=HotCoffee boot splash (%s)\nModuleName=script\n\n"
        "[script]\nImageDir=/usr/share/plymouth/themes/%s\nScriptFile=/usr/share/plymouth/themes/%s/%s.script\n"
        % (c["name"], NAME, NAME, NAME))
    return out


def preview(theme, path, width=960, height=540, lit=10):
    """A still picture of the splash (without the title text) to look at before installing."""
    c = tokens_of(theme)
    desk = rgba(c["desk"])
    layers = []
    cup_w, cup_h = 20 * SCALE, 16 * SCALE
    cx, cy = width // 2, height // 2
    panel_w = 18 * 2 + BLOCKS * BLOCK_W + (BLOCKS - 1) * 4
    px, py = cx - panel_w // 2, cy + 10

    ink, paper, accent = rgba(c["ink"]), rgba(c["paper"]), rgba(c["accent"])
    cupc = {"O": ink, "F": paper, "C": ink, "H": rgba(c["fill"])}

    def at(x, y):
        # cup
        ux, uy = x - (cx - cup_w // 2), y - (cy - cup_h - 30)
        if 0 <= ux < cup_w and 0 <= uy < cup_h:
            v = cupc.get(CUP[uy // SCALE][ux // SCALE])
            if v:
                return v
        sx, sy = ux, uy + 6 * SCALE
        if 0 <= sx < cup_w and 0 <= sy < 6 * SCALE and STEAM[0][sy // SCALE][sx // SCALE] == "S":
            return paper
        # panel with its shadow
        bx, by = x - px, y - py
        if 0 <= bx < panel_w + 4 and 0 <= by < 88:
            inside = bx < panel_w and by < 84
            if not inside:
                if bx >= 4 and by >= 4:
                    return rgba(c["shadow"])
            elif bx < 2 or by < 2 or bx >= panel_w - 2 or by >= 82 or 26 <= by < 28:
                return ink
            elif by < 26:
                return ink if 14 <= bx < panel_w - 14 and by in (9, 13, 17) and not (panel_w // 2 - 50 < bx < panel_w // 2 + 50) else rgba(c["title"])
            else:
                kx, ky = bx - 18, by - 44
                if 0 <= ky < BLOCK_H and kx >= 0:
                    i, ox = kx // (BLOCK_W + 4), kx % (BLOCK_W + 4)
                    if i < BLOCKS and ox < BLOCK_W:
                        edge = ox < 2 or ky < 2 or ox >= BLOCK_W - 2 or ky >= BLOCK_H - 2
                        return ink if edge else (accent if i < lit else paper)
                return paper
        return desk
    png(path, width, height, at)
    return path


def steps(what, theme_name=""):
    hooks = "sudo sed -i '/^HOOKS=/{/plymouth/!s/udev/udev plymouth/}' /etc/mkinitcpio.conf"
    if what == "install":
        return ["sudo pacman -S --needed plymouth",
                "hotcoffee splash build",
                "sudo rm -rf /usr/share/plymouth/themes/%s && sudo cp -r %s /usr/share/plymouth/themes/" % (NAME, OUT),
                "sudo plymouth-set-default-theme %s" % NAME]
    if what == "test":
        return ["# From a console (Ctrl + Alt + F3, log in): shows the splash for 8 seconds, then gives the console back",
                "sudo plymouthd && sudo plymouth --show-splash && for i in 1 2 3 4 5 6 7 8; do sleep 1; "
                "sudo plymouth --update=test$i; done; sudo plymouth --quit"]
    if what == "enable":
        return ["# 1. the splash in the early boot image",
                hooks, "sudo mkinitcpio -P",
                "# 2. 'quiet splash' on the kernel line (systemd-boot entries)",
                "sudo sed -i '/^options/{/splash/!s/$/ quiet splash/}' /boot/loader/entries/*.conf",
                "# Undo: hotcoffee splash disable. If a start ever hangs: press e at the boot menu and delete 'splash'."]
    if what == "disable":
        return ["sudo sed -i '/^options/s/ quiet splash//' /boot/loader/entries/*.conf",
                "sudo sed -i '/^HOOKS=/s/ plymouth//' /etc/mkinitcpio.conf",
                "sudo mkinitcpio -P"]
    if what == "update":
        return ["# after a theme change: new colours into the boot image",
                "hotcoffee splash build",
                "sudo rm -rf /usr/share/plymouth/themes/%s && sudo cp -r %s /usr/share/plymouth/themes/" % (NAME, OUT),
                "sudo plymouth-set-default-theme -R %s" % NAME]
    raise ValueError(what)
