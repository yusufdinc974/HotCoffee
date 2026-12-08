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
| Theme switcher, 4 starter themes | working: Hyprland, kitty, shell, wallpaper |
| Quickshell bar and island | first version |
| Wallpapers from wallhaven, downloaded on demand | working |
| Agents workspace (Claude Code first, others through adapters) | planned |
| Settings app | planned |

## Themes

Lavender Haze (default), Sakura, Night and Ink. 22 are planned.

![Lavender Haze desktop with the island open](docs/screenshots/lavender-haze-desktop.jpg)

| Sakura | Night |
| --- | --- |
| ![Sakura](docs/screenshots/sakura.jpg) | ![Night](docs/screenshots/night.jpg) |

| Lavender Haze | Ink |
| --- | --- |
| ![Lavender Haze](docs/screenshots/lavender-haze.jpg) | ![Ink](docs/screenshots/ink.jpg) |

A theme is one small JSON file in `themes/`: eight colour tokens (`bg`,
`surface`, `text`, `muted`, `accent`, `working`, `needs`, `done`), a few terminal
colours and a list of wallhaven wallpaper ids. Wallpapers are not stored in
this repo; they are downloaded from wallhaven to
`~/.local/share/hotcoffee/wallpapers/` and belong to their artists. Drop your own into
`~/.config/hotcoffee/themes/`.

## Install

Needs Arch Linux with Hyprland 0.55 or newer (Lua config) and Python 3.

```sh
sudo pacman -S --needed hyprland kitty quickshell awww grim slurp wl-clipboard \
    brightnessctl playerctl ttf-jetbrains-mono-nerd inter-font
git clone https://github.com/yusufdinc974/HotCoffee
cd HotCoffee
./install.sh                    # asks for your keyboard layout
hotcoffee wallpaper fetch all   # downloads the themes' wallpapers from wallhaven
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
| Super + W | Next wallpaper of the theme |
| Super + A | Open or close the island |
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
shell/         the Quickshell interface (QML): bar chips and island
themes/        colour themes
bin/rice       the command line tool (installed as `hotcoffee`)
install.sh     per-user installer
```

## License

MIT
