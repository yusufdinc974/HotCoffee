# Installing HotCoffee

Needs Arch Linux (Hyprland 0.55 or newer, with its Lua config). Everything else the installer can fetch.

```sh
git clone https://github.com/yusufdinc974/HotCoffee
cd HotCoffee
./install.sh
```

The installer runs in the terminal and is driven by the keys alone. Its first
screen offers two ways in:

- **Default**: HotCoffee exactly as it ships. Mint Soda, the strip bar along
  the top, every package, the apps of the Default set (Spotify, VS Code,
  Discord through Vesktop, Obsidian, Firefox, Zathura, mpv, btop, cava, the
  chess.com window, Claude) and all 85 wallpapers. Only the keyboard layout and
  the screen size are checked, because they differ per computer; both are
  detected (`localectl`, the screen's resolution) and can be changed.
- **Custom**: the same steps one at a time: keyboard, screen size, clock,
  theme (a grid of cards), bar position and shape, coding agents and the game
  layer, terminal / file manager / browser, packages, apps, wallpapers, and the
  login screen and boot splash. Each step starts from the Default answer.

Nothing happens before the last page, which lists everything: your choices,
the files written in your home folder, every package (with its repository,
size and whether it is installed already), every app with where each piece
comes from, and every wallpaper with its size, uploader and wallhaven page.
Tab jumps from part to part; **Install**, **Go back** and **Cancel** sit
under it.

| Keys | |
| --- | --- |
| Up / Down (or j / k) | move in a list; scroll the last page |
| Left / Right | move in the theme grid and between buttons; in a list, Left goes back |
| Space | tick or untick (checklists); `a` ticks or unticks all |
| Enter | choose, or finish a checklist |
| Tab / Shift + Tab | next / previous part of the last page |
| Esc or Backspace | back one step |
| q | leave; nothing has been changed |

Where things come from:

| What | From |
| --- | --- |
| Packages, and the apps Arch ships | Arch's own repositories (core, extra; Steam from multilib), all in one `sudo pacman -S --needed`, which asks for your password in the terminal. No AUR, no Flatpak. |
| Discord | Vesktop's own release on GitHub (`Vencord/Vesktop`), checksum checked, into `~/.local/share/hotcoffee/apps/` |
| Spotify's theming | Spicetify's release on GitHub (`spicetify/cli`), checksum checked, into `~/.spicetify/` |
| Claude | Anthropic's signed Linux package (downloads.claude.ai), into `~/.local/share/hotcoffee/apps/` |
| Chess.com | made here: a Firefox window of its own |
| Wallpapers | wallhaven.cc, listed with credits in `setup/wallpapers.json`; never stored in this repo |

The login screen and the boot splash touch system files, so they are off in
Default. Ticked in Custom (or `--greeter`, `--splash`), they are set up, and
you switch them on yourself after a test (`hotcoffee greeter test`, then
`enable`; `hotcoffee splash enable`). Every step reports how it went, and the
whole run is written to `~/.local/state/hotcoffee/install.log`.

Every answer is written to `~/.config/hotcoffee/settings.json` and remembered
under `setup.` in the same file with the same path (`setup.bar.position`), which
is what "Reset this page" in the settings window and `hotcoffee unset` return
to. `hotcoffee setup` asks again later; it only changes what you answer, so
everything you changed elsewhere stays.

Without questions:

```sh
./install.sh --dry-run      # go through the installer; nothing is installed or written
./install.sh --default      # the Default setup, asking nothing (prints the full list first)
./install.sh --default --dry-run --wallpapers theme   # only the chosen theme's pictures
./install.sh --layout tr --variant f --theme sakura --bar-position left --bar-shape capsule
./install.sh --yes          # ask nothing: what is already set, else what this machine has
./install.sh --apps spotify,vscode,discord --packages   # these apps and the desktop's packages
hotcoffee setup --scale 1.25 --clock 12
```

## What the installer touches

Nothing system-wide apart from the packages (and the login screen and boot splash, if you tick them). Your other desktop stays on the login screen, and any
file that is replaced or edited is first copied to
`~/.local/share/hotcoffee/backups/<date-time>/`.

| Path | What happens |
| --- | --- |
| `~/.config/hotcoffee/settings.json` | your settings: only the answered keys and `setup.*` are written |
| `~/.config/hotcoffee/install.json` | a note of what was created and backed up, for `uninstall.sh` |
| `~/.config/hypr/hyprland.lua` | replaced by a ten-line entry file that loads this repo (the old one, and `hyprland.conf`, are backed up) |
| `~/.config/kitty/kitty.conf` | one `include` line is appended (backed up first) |
| `~/.local/bin/hotcoffee` | a link to `bin/rice` in this repo |
| `~/.local/state/hotcoffee/` | generated files: `hypr.lua`, `kitty.conf`, `theme.json` |
| `~/.local/share/hotcoffee/wallpapers/` | the wallpapers you chose to download, with a `SOURCES.txt` of credits per theme |
| `~/.claude/settings.json`, `~/.codex/hooks.json` | only for the agents you tick: hooks are added and a `.bak-<date-time>` copy is kept beside the file |
| packages and apps | one `sudo pacman -S --needed ...` in your terminal (pacman asks for your password); Vesktop and Claude go to `~/.local/share/hotcoffee/apps/`, Spicetify to `~/.spicetify/` |
| `/var/lib/hotcoffee-greeter`, `/usr/share/plymouth/themes/hotcoffee` | only if you tick the login screen or the boot splash |

`XDG_CONFIG_HOME`, `XDG_STATE_HOME` and `XDG_DATA_HOME` are respected.

## Uninstall

```sh
./uninstall.sh --dry-run    # print what would be removed and restored
./uninstall.sh              # remove the link, the entry file, the kitty include and the agent hooks; restore the backups
./uninstall.sh --purge      # also remove settings.json, the generated files and the wallpapers
```

Without `--purge` your settings stay, so installing again brings the same
desktop back. The backups, the repo folder and the packages are never removed.

## Testing the installer

`./install.sh --dry-run` goes through every screen and prints every step it
would take; nothing is installed or written. `python3 -m unittest
tests.test_installer tests.test_setup` checks the plan, the wallpaper list,
the screens and the install steps in a throwaway home folder, with a stand-in
for sudo (`HOTCOFFEE_SUDO`).

The wallpaper list `setup/wallpapers.json` is made from the ids in
`themes/*.json`: after changing a theme's pictures, run
`python3 setup/wallpaper_manifest.py` (the tests fail until it is up to date).
