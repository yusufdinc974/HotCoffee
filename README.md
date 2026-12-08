# HotCoffee

A Hyprland desktop built around AI coding agents and your own projects.

One stable interface, drawn by a single Quickshell shell: an island at the top
for agents, music and alerts, small chips in the corners, an agent drawer, and
window borders tinted by what each agent is doing. Themes only change colours
and wallpapers, never the layout. Nearly everything else (bar position and
shape, modules, gaps, motion) is a setting.

> Early work in progress. Built step by step in the open.

## Status

| Piece | State |
| --- | --- |
| Hyprland config (Lua) | working |
| Theme switcher, 4 starter themes | working for Hyprland and kitty |
| Quickshell bar and island | next |
| Agents workspace (Claude Code first, others through adapters) | planned |
| Wallpapers from wallhaven, downloaded at install | planned |
| Settings app | planned |

## Themes

Lavender Haze (default), Sakura, Night and Ink. 22 are planned.

| Lavender Haze | Sakura |
| --- | --- |
| ![Lavender Haze](docs/screenshots/step1-lavender.png) | ![Sakura](docs/screenshots/step1-sakura.png) |

| Night | Ink |
| --- | --- |
| ![Night](docs/screenshots/step1-night.png) | ![Ink](docs/screenshots/step1-ink.png) |

A theme is one small JSON file in `themes/`: eight colour tokens (`bg`,
`surface`, `text`, `muted`, `accent`, `working`, `needs`, `done`), a few terminal
colours and a list of wallhaven wallpaper ids. Drop your own into
`~/.config/hotcoffee/themes/`.

## Install

Needs Arch Linux with Hyprland 0.55 or newer (Lua config) and Python 3.

```sh
sudo pacman -S --needed hyprland kitty quickshell awww grim slurp wl-clipboard ttf-jetbrains-mono-nerd
git clone https://github.com/yusufdinc974/HotCoffee
cd HotCoffee
./install.sh          # asks for your keyboard layout
```

The installer changes nothing system-wide, and copies any file it replaces to
`~/.local/share/hotcoffee/backups/`. Your other desktop stays on the login
screen.

## Use

| Keys | Action |
| --- | --- |
| Super + Return | Terminal |
| Super + Q | Close window |
| Super + 1…9 | Workspace (Shift moves the window there) |
| Super + arrows | Focus (Shift moves, Ctrl resizes) |
| Super + F | Fullscreen |
| Super + G | Float or tile |
| Super + T | Next theme |
| Print | Screenshot a region |
| Super + Shift + E | Log out |

```sh
hotcoffee theme list
hotcoffee theme sakura
```

Settings live in `~/.config/hotcoffee/settings.json`; your own Hyprland tweaks
go in `~/.config/hypr/user.lua`.

## Layout of this repo

```
brand.conf     the name, in one place
hypr/          Hyprland configuration (Lua)
themes/        colour themes
bin/rice       the command line tool (installed as `hotcoffee`)
install.sh     per-user installer
```

## License

MIT
