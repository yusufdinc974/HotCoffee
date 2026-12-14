<p align="center">
  <img src="docs/media/banner.png" alt="HotCoffee" width="820">
</p>

<p align="center">
  <img alt="Arch Linux" src="https://img.shields.io/badge/Arch_Linux-0f2e26?style=flat-square&logo=archlinux&logoColor=a8f0d0">
  <img alt="Hyprland 0.55+" src="https://img.shields.io/badge/Hyprland-0.55%2B_(Lua)-0f2e26?style=flat-square&logoColor=a8f0d0">
  <img alt="Quickshell" src="https://img.shields.io/badge/shell-Quickshell_(QML)-0f2e26?style=flat-square">
  <img alt="Keyboard first" src="https://img.shields.io/badge/mouse-optional-ff5f87?style=flat-square">
  <img alt="MIT" src="https://img.shields.io/badge/license-MIT-1faa6f?style=flat-square">
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#themes">Themes</a> ·
  <a href="#your-coding-agents">Agents</a> ·
  <a href="#quests-xp-and-titles">Quests</a> ·
  <a href="#the-launcher">Launcher</a> ·
  <a href="#music-media-and-games">Music</a> ·
  <a href="#every-key">Keys</a>
</p>

<p align="center">
  <img src="docs/media/hero.webp" alt="The HotCoffee desktop with the Party of agents, the Quest log and music effects, going through all eight themes" width="100%">
</p>

**HotCoffee** turns Hyprland into a small, retro, keyboard-first desktop: flat
pastel windows with an ink outline and a hard shadow, a bar and an "island"
drawn by one Quickshell shell, and a desk that keeps an eye on your coding
agents. Claude Code and Codex (or anything that can run one command) report
what they are doing, and the whole desktop shows it: window borders change
colour, the island opens when an agent needs a yes, and a little Party of
monitors tells you who is working, who is waiting and who is done.

Around that sits everything a daily desktop needs, in the same look: eight
themes, six bar layouts, a launcher with pickers, modes, a focus timer,
workspace snapshots, a reading corner, music effects, a games shelf, capture
and clipboard windows, quick settings, a calendar, and a settings window for
nearly all of it. Every window works from the keys alone.

> All pictures on this page were recorded in a sandboxed session with made-up
> projects, agents, books, games and music. Wallpapers come from
> [wallhaven](https://wallhaven.cc) and belong to their artists.

<table>
<tr>
<td width="50%" valign="top">

**🎨 Looks**
- [8 themes](#themes) with a picker, drawn patterns or wallpapers
- [6 bar layouts](#bar-layouts) on any edge, changed live
- [Apps in the theme's colours](#apps-that-wear-the-theme): GTK, Qt, Spotify, VS Code, Discord, Obsidian, Firefox, web apps

**🤖 Agents**
- [Live state everywhere](#your-coding-agents): borders, island, the Party
- Allow or deny from the desktop, a story per agent, Today, Usage, Toolkit
- [A lock screen that keeps the work in view](#locked-but-still-watching)

**🎮 Play**
- [Quests, XP and titles](#quests-xp-and-titles) from real work
- [Music effects, Media and a games shelf](#music-media-and-games), games on the NVIDIA card

</td>
<td width="50%" valign="top">

**⌨️ Daily driving**
- [Launcher](#the-launcher): apps, maths, emoji, symbols, colours, agents, web apps
- [Modes](#modes): Focus, Zen, Meeting, Cinema, Gaming
- [Focus timer, snapshots, calendar, notes](#focus-snapshots-calendar-and-notes)
- [Reading corner](#reading-corner) with its own comic and AO3 reader
- [Capture and clipboard](#capture-and-clipboard)
- [Overview, Alt + Tab, notifications, quick settings](#overview-notifications-and-quick-settings)
- [Settings for nearly everything](#settings) and [a key sheet](#every-key)
- [Login screen, boot splash, VPN, battery, updates, backup](#and-the-rest)

</td>
</tr>
</table>

## Install

```sh
git clone https://github.com/yusufdinc974/HotCoffee
cd HotCoffee
./install.sh
```

Needs Arch Linux with Hyprland 0.55 or newer (its Lua config); the installer
fetches the rest. It opens with two ways in:

- **Default** is HotCoffee exactly as it ships: Mint Soda, the strip bar along
  the top, every package, 11 apps and 85 wallpapers. Only the keyboard layout
  and the screen size are checked, because those differ per computer.
- **Custom** goes step by step (keyboard, screen, clock, theme, bar, agents,
  apps, packages, wallpapers, login screen), each step starting from the
  Default answer.

Before anything is installed, a review page lists every package, app and
wallpaper and where each one comes from. It all works with the keys alone, and
`q` leaves with nothing changed.

<p align="center">
  <img src="docs/media/installer.webp" alt="The installer: Default, the check page and the review page with every package, app and wallpaper" width="100%">
</p>

```sh
./install.sh --dry-run    # go through every screen; nothing is installed or written
./install.sh --default    # the Default setup, asking nothing (prints the full list first)
```

What the installer touches, how to uninstall, and every option:
**[docs/INSTALL.md](docs/INSTALL.md)**.

<details>
<summary><b>The Custom path</b></summary>
<br>
<img src="docs/media/installer-custom.webp" alt="The installer's Custom path: keyboard, screen, clock, the theme grid and the bar" width="100%">
</details>

## Themes

A theme only changes colours and wallpapers, never the layout. Eight of them,
five light and three dark, plus **Auto**, which takes its colours from the
wallpaper you are looking at:

<p align="center">
  <img src="docs/media/themes.jpg" alt="The same desk in all eight themes: Mint Soda, Lavender, Sakura Milk, Peach Soda, Classic Mono, Night Shift, Amber Terminal and Deep Sea" width="100%">
</p>

**Super + Shift + T** opens the theme picker: every theme as a little desk
with its wallpaper, a window in its colours and its bar. Arrows look, Enter
puts it on, **B** picks the bar's colour for that theme (its own, light or
dark), and **Super + T** steps to the next theme from anywhere.

<p align="center">
  <img src="docs/media/theme-picker.webp" alt="The theme picker along the bottom of the screen" width="100%">
</p>

**Super + W** shows the theme's six drawn patterns (grid, dots, checks,
stripes, scan lines, weave) and its pictures as a strip; the desk changes as
you move, Enter keeps it. "Get the rest" downloads the missing pictures, "Open
the folder" takes your own, and "Change it by itself" shuffles every few
minutes.

<p align="center">
  <img src="docs/media/wallpapers.webp" alt="The wallpaper picker" width="100%">
</p>

A theme is one small JSON file in `themes/`: `ink` (outlines and text),
`paper` (windows), `shadow`, `title`, five `fills`, the `desk` and its
`pattern`, `screen` colours for terminals, the agent colours `working`,
`needs` and `done`, an `accent`, a `mode` (light or dark) and its wallhaven
picture ids. Drop your own into `~/.config/hotcoffee/themes/`.

```sh
hotcoffee theme list
hotcoffee theme sakura
hotcoffee theme bar dark            # this theme's bar: theme | light | dark
hotcoffee wallpaper pattern dots
```

## Bar layouts

The bar sits on any edge in one of six shapes, separate from the theme, and
changes at once. On the left or right the workspaces stack and the island
unfolds sideways; windows always keep clear of it.

<p align="center">
  <img src="docs/media/bars.jpg" alt="Six bar layouts: strip, island, segmented, a pill dock at the bottom, a capsule on the left and a rail on the right" width="100%">
</p>

<details>
<summary><b>Watch it change</b></summary>
<br>
<img src="docs/media/bars.webp" alt="Bar layouts changing live" width="100%">
</details>

| Shape | What it looks like |
| --- | --- |
| `strip` | a classic bar from edge to edge (the default) |
| `island` | a chip at each end and the island between them |
| `segmented` | floating pieces: workspaces, island, network, volume, battery, clock |
| `pill` | one floating pill in the middle, like a dock |
| `capsule` | a bar with a gap all around it |
| `line` | a thin line of colour; the island opens from its middle |

```sh
hotcoffee set bar.position left bar.shape capsule
hotcoffee set bar.position bottom bar.shape pill    # a dock
hotcoffee unset bar.position bar.shape              # back to the default
```

## Your coding agents

Agents report through small adapters, and the desktop shows it. Each agent's
window border takes its state colour (blue working, pink needs you, green
done), the island lists every session with a light and opens by itself when
one needs you, with **Allow**, **Deny** and a jump to its terminal right
there. A soft chime plays when one newly needs you, and an agent that stops on
a limit, an error or a crash says so in plain words.

<p align="center">
  <img src="docs/media/agents-desk.webp" alt="Three agent terminals: their borders change colour and the island opens with Allow and Deny when one needs you" width="100%">
</p>

**The Party** (Super + Shift + A) draws every agent as a little monitor in its
own colour: a blinking cursor while it works, "?" when it needs you, "ok" when
it is done; helpers sit under their agent as smaller monitors. "Your call" sits
on top when one asks before doing something: **A** allows, **D** denies, **O**
opens its terminal. Enter on an agent reads its story in plain words; the tabs
hold **Today** (what finished, with a search back through the week),
**Toolkit** and **Usage** (tokens and time per agent and project, 14 days, and
how full each running agent's context is).

<p align="center">
  <img src="docs/media/agents-party.webp" alt="The Party window: Your call, the story of an agent, Today, Toolkit and Usage" width="100%">
</p>

**Toolkit** shows what your agents can use in one project or everywhere: MCP
servers, skills, plugins, hooks, subagents and instruction files, each with a
switch for Claude Code and one for Codex. Nothing is written until you have
seen the change as a diff and pressed Apply, and Undo puts it back. Presets
set a project up in one go (Godot game, Web app, School writing), or save your
own.

**+ New agent** (or `c ` in the launcher) opens the launch pad: pick Claude or
Codex, the project, a fresh worktree if you like, and a first prompt. Saved
prompts can have blanks like `{file}`; `{project}`, `{branch}` and `{date}`
fill in by themselves.

<p align="center">
  <img src="docs/media/agents-launch.webp" alt="The launch pad for a new agent" width="80%">
</p>

### Locked, but still watching

**Super + Shift + L** locks the screen but shows a board of your agent
sessions (state, how long, what kind of step), so you can see from across the
room that the work goes on. It never shows prompts, files or output, and the
laptop does not sleep while an agent works. Left and Right switch to the plain
lock.

<p align="center">
  <img src="docs/media/agents-lockwatch.webp" alt="The agents watch lock screen and the plain lock" width="100%">
</p>

> [!IMPORTANT]
> The lock screen is off until you run `hotcoffee set lock.enabled true`. Try
> it in a nested Hyprland first (run `Hyprland` from a terminal, press
> Super + L in that window, unlock with your password): a lock screen that
> cannot check your password locks you out.

Wire up your agents (a backup of each file is kept):

```sh
hotcoffee agent install claude-code    # hooks in ~/.claude/settings.json
hotcoffee agent install codex          # hooks in ~/.codex/hooks.json; run /hooks in Codex once to trust them
```

Anything else can report with one command, and a new adapter is one small
Python file in `hub/adapters/`:

```sh
hotcoffee agent emit --agent my-bot --session run-1 --kind tool --tool shell --detail "npm test"
hotcoffee agent emit --agent my-bot --session run-1 --kind needs --detail "Deploy to production?"
hotcoffee agent emit --agent my-bot --session run-1 --kind done --detail "All green"
```

Agents on another machine with HotCoffee's hooks can be watched over your
normal ssh login: `hotcoffee set agents.hosts "me@server"`.

## Quests, XP and titles

**Super + O** opens the Quest log. Anything can be a quest: type your own, and
whatever your agents are working on shows up as agent quests, along with
reading goals and today's meetings. On top sits you, the operator, with a
level, the title it earned (from "Unpaid Intern" upwards), XP towards the next
one and a streak of busy days; the bar shows the same in small.

XP only comes from real things: an agent finished a request (+10), you
answered its question (+5), you ticked off a quest (+20), a merged pull
request (+15), a new busy day in a row (+5). Signed in with `gh`, your review
requests, issues and pull requests become quests too (read-only, no token is
stored). `hotcoffee game off` turns it all into a plain to-do list.

<p align="center">
  <img src="docs/media/quests.webp" alt="The Quest log: adding a quest, ticking one off for XP and a new title, then the Today, Worlds, Badges and Log tabs" width="70%">
</p>

## The launcher

**Super + Space**: type to find an app (the ones you open most come first), or
start with a prefix:

<table>
<tr>
<td width="55%">
<img src="docs/media/launcher.webp" alt="The launcher: apps, a sum, themes, emoji, symbols, colours, agents and a web app" width="100%">
</td>
<td width="45%">

| Type | It does |
| --- | --- |
| `> htop` | runs a command |
| `= 12 * (3 + 4)` | works it out |
| `t sak` | switches theme |
| `a ` | jumps to a running agent |
| `c ` | starts an agent |
| `e heart` | emoji |
| `u arrow` | symbols and kaomoji |
| `#f80` | colours: hex, rgb, hsl, a palette, pick from the screen |
| `s ` | capture |
| `v ` | clipboard history |
| `w chess.com` | makes a site an app |
| `~/Videos/a.mp4` | opens a file or folder; suggests as you type |

</td>
</tr>
</table>

## Modes

One key changes gaps, the bar, pop-ups and animations together. **Super + M**
opens the menu; **Super + F1** to **F6** switch directly.

<p align="center">
  <img src="docs/media/modes.webp" alt="The mode menu, then Focus, Zen and Cinema modes" width="100%">
</p>

| Mode | Key | What changes |
| --- | --- | --- |
| Normal | Super + F1 | everything on |
| Focus | Super + F2 | a thin line for a bar, other windows dim, pop-ups wait; optional timer |
| Zen | Super + F3 | the window in front fills the screen, nothing else is drawn |
| Meeting | Super + F4 | silent pop-ups, a chip for the microphone and camera, a call window on top |
| Cinema | Super + F5 | no bar, no gaps, the rest dims |
| Gaming | Super + F6 | blur, shadows, animations and effects off; switches on by itself when a game opens |

## Focus, snapshots, calendar and notes

<table>
<tr>
<td width="50%" valign="top">

**Focus timer** (Super + H): Pomodoro rounds for a quest. A round turns on do
not disturb and Focus mode, and each finished one puts a tomato on the quest
and earns XP. P pauses, M adds five minutes, S stops.

<img src="docs/media/focus.webp" alt="The focus timer" width="100%">
</td>
<td width="50%" valign="top">

**Snapshots** (Super + Y): save the windows open now under a name, bring them
back later, each on its own workspace and terminals in their folders. Put one
on Super + Ctrl + 1…4, or bring one back at login.

<img src="docs/media/snapshots.webp" alt="Workspace snapshots" width="100%">
</td>
</tr>
<tr>
<td width="50%" valign="top">

**Calendar** (Super + C, or a click on the clock): the month and the picked
day with a small form to add something. Plain `.ics` files through
[khal](https://github.com/pimutils/khal); Google, Nextcloud or any CalDAV can
sync in with vdirsyncer.

<img src="docs/media/calendar.webp" alt="The calendar" width="100%">
</td>
<td width="50%" valign="top">

**Quick note** (Super + Shift + N): a ruled sheet over anything; Ctrl + Enter
saves it to `Inbox.md` in your notes folder (point it at an Obsidian vault).
**Projects** (Super + Shift + P) and **School** (Super + Shift + C) are below.

<img src="docs/media/note.png" alt="Quick note" width="100%">
</td>
</tr>
</table>

**Projects** shows a card per git repository, the last one you touched first:
**Code** opens it on an empty workspace with your editor and two terminals,
**Web** a browser with a terminal, **+ Agent** the launch pad. Godot projects
get **Run** and **Godot** buttons. **School** shows today's classes and the
week ahead from your calendar, with Teams, your notes and Meeting mode a key
away.

<p align="center">
  <img src="docs/media/projects.png" alt="The Projects window with a Godot card" width="49%">
  <img src="docs/media/school.png" alt="The School window" width="49%">
</p>

## Reading corner

**Super + R** lists the PDFs, EPUBs, comics (CBZ, CBR) and saved AO3 works in
your reading folders, with how far you got in each. A daily pages goal is a
quest, and finishing a book earns XP. Comics and AO3 works open in HotCoffee's
own reader in the theme's colours (Left and Right turn pages, R reads right to
left for manga, + and - change the text size); paste an AO3 link to keep a work
for offline reading. PDFs and EPUBs open in Sioyek, Zathura or Foliate.

<table>
<tr>
<td width="40%"><img src="docs/media/reading.webp" alt="The reading corner" width="100%"></td>
<td width="60%"><img src="docs/media/reader.webp" alt="HotCoffee's own reader: a comic, then an AO3 work" width="100%"></td>
</tr>
</table>

## Music, media and games

While a song plays the desk moves with it: a band of sound levels behind your
windows (blocks, bars or peaks), the bar's and island's hard shadows jump on
the beat, a "Now playing" card slides in when the song changes, and a record
made from the cover turns in the corner. The levels come from `cava`, only
while something plays.

<p align="center">
  <img src="docs/media/music.webp" alt="Music effects: the level band, the record and the Now playing card" width="100%">
</p>

**Super + P** opens Media: what is playing, large, in the colours of its
cover, with every player and apps to start. The **Games** tab (Super + Shift +
G) is one shelf for Steam, Heroic, Lutris, Prism Launcher and other games,
newest played first. On a laptop with Intel graphics and an NVIDIA card, games
start on NVIDIA and the desktop stays on Intel; Gaming mode switches on by
itself while one runs.

<p align="center">
  <img src="docs/media/media.webp" alt="The Media window and the games shelf" width="90%">
</p>

## Capture and clipboard

<table>
<tr>
<td width="50%" valign="top">

**Super + X**: a region, a window or the screen, a timer, sound for
recordings, and your last shots. **Print** takes a region, **Ctrl + Print**
lets you draw on it, **Alt + Print** copies the text in it, **Super + Shift +
X** records.

<img src="docs/media/capture.webp" alt="The capture window" width="100%">
</td>
<td width="50%" valign="top">

**Super + Shift + V**: what you copied, text and pictures, with a search and a
preview. Enter copies it again, Ctrl + P pins it, Shift + Delete forgets it.

<img src="docs/media/clipboard.webp" alt="Clipboard history" width="100%">
</td>
</tr>
</table>

## Overview, notifications and quick settings

**Super + Tab** shows every workspace and its windows; arrows and Enter go
there, or drag a window to another workspace. **Super + Shift + Tab** opens it
to send the focused window instead: arrows and Enter, a number, or N for a new
empty workspace. **Super + Shift + 1…9, 0** sends it straight there, empty
workspaces included, and **Super + Shift + Space** to the next empty one.
**Alt + Tab** switches windows, most recent first.

<p align="center">
  <img src="docs/media/overview.webp" alt="The overview and the Alt + Tab switcher" width="100%">
</p>

<table>
<tr>
<td width="62%" valign="top">

The shell is the notification daemon: pop-ups under the status chip (urgent
ones stay), and **Super + N** opens the centre, grouped by app, with do not
disturb and quiet hours. Volume and brightness show a small pill.

<img src="docs/media/notifications.webp" alt="Notifications and the notification centre" width="100%">

**Super + Shift + E** is the power menu (the risky choices ask twice).

<img src="docs/media/power.webp" alt="The power menu" width="100%">
</td>
<td width="38%" valign="top">

**Super + I**: Wi-Fi, Bluetooth, do not disturb, night light, keep awake,
VPN, the microphone, the power profile, and sliders for sound and brightness.
The arrows on a tile list networks and devices to join or pair. Under
**Apps**, every app that plays sound gets its own slider and mute; a right
click on the bar's volume goes straight there (`hotcoffee quick apps`).

<img src="docs/media/quick-settings.png" alt="Quick settings" width="100%">
</td>
</tr>
</table>

## Settings

**Super + ,** opens the settings window: theme, bar, agents, windows (gaps,
borders, opacity, blur, animations, the terminal), music, focus, reading,
games, capture, system, battery, lock and login, backup and keyboard. Up and
Down pick a page, Right goes in, the arrows change things, and the desktop
follows at once. Each page has a "Reset this page" button.

<p align="center">
  <img src="docs/media/settings.webp" alt="Settings: moving through the pages and changing the bar shape live" width="100%">
</p>

The window is a friendly face for one file, `~/.config/hotcoffee/settings.json`;
edit it by hand or from a terminal and the desktop follows too:

```sh
hotcoffee set look.gaps_out 20 look.border 3   # several at once
hotcoffee unset look.gaps_out                  # back to the default
hotcoffee settings windows                     # open the window on a page
```

<details>
<summary><b>The most used keys in settings.json</b></summary>

| Keys | What they change |
| --- | --- |
| `theme` | the colour theme |
| `bar.position`, `bar.shape`, `bar.height`, `bar.clock24h`, `bar.tray`, `bar.system` | the bar |
| `look.scale` (`fit`, `auto` or a number), `look.gaps_in`, `look.gaps_out`, `look.border`, `look.rounding`, `look.blur`, `look.animations` | windows |
| `look.opacity`, `look.opacity_inactive`, `look.shadow`, `look.terminal_opacity`, `look.terminal_font_size` | how solid windows and the terminal are |
| `look.tint_terminal`, `look.tint_shell`, `look.tint_apps`, `look.tint_webapps` (percent) | how strongly things take the theme's colours |
| `music.effects`, `music.style`, `music.colour`, `music.record`, `music.card`, `music.fps` | the music effects |
| `idle.dim`, `idle.off`, `idle.suspend` (seconds, 0 never) | when the screen dims, turns off and sleeps |
| `agents.approve`, `agents.sound`, `agents.quiet_minutes`, `agents.hosts` | the agents |
| `weather.city`, `notifications.timeout`, `night.temperature`, `power.batteryLow` | everything else on the System page |
| `keyboard.layout`, `keyboard.variant` | the keyboard |

</details>

## Apps that wear the theme

Changing the theme recolours GTK apps (through `adw-gtk-theme` and libadwaita's
colour names) and Qt apps (through `qt6ct`), and these, at the strength of
Settings > Theme > Apps:

| App | How it follows the theme |
| --- | --- |
| Spotify | live, through a small Spicetify extension |
| VS Code | live: `workbench.colorCustomizations` |
| Discord (Vesktop) | live: a theme built on Midnight by refact0r |
| Obsidian | live: a CSS snippet in every vault |
| Firefox | from its next start: `userChrome.css` |
| Zathura, mpv, btop, cava | every new window (cava live) |
| LibreOffice, OBS Studio | through the GTK and Qt colours |
| Claude | light or dark with the theme |
| Web apps | live: a see-through layer in the theme's hue |

**Any site can become an app**: `w chess.com` in the launcher (or
`hotcoffee webapp add "Name" https://site`) gives it its own window with no
tabs or address bar, its own sign-in, the site's icon in the launcher, and the
theme's colours, which change the moment the theme does. Files of yours that
have to change are copied once to `<name>.hotcoffee-backup`, and `uninstall.sh`
puts them back.

## And the rest

- **Key sheet** (Super + K): every key, read from `hypr/modules/binds.lua`, with a search.
- **Login screen** (`hotcoffee greeter`): a themed greetd greeter with a plain text login as a fallback.
- **Boot splash** (`hotcoffee splash`): a Plymouth theme drawn from the HotCoffee theme, a steaming cup.
- **VPN**: WireGuard and OpenVPN through NetworkManager, a tile in quick settings and a shield in the bar.
- **Network window** (Super + Shift + I): Wi-Fi and Bluetooth in full, hidden networks, a pairing helper.
- **Battery**: health, a charge limit where the firmware has one, a power profile for battery and charger.
- **Updates** (Super + U): pacman, Flatpak and HotCoffee itself, and a sign when a restart is due.
- **Backup**: settings, quests, calendar and more in one file, made daily by itself.
- **Privacy**: a red sign while an app uses the microphone, the camera or shares the screen.
- **Quiet hours**: do not disturb on a schedule, with a bell in the bar while it holds pop-ups.
- **Helpers**: password prompts, idle dimming, clipboard history, copies that last and USB mounting start with the session when their package is there (`hotcoffee helpers`).
- **Keep awake** (`hotcoffee awake toggle`), **night light** (`hotcoffee night 3500`), **weather** (`hotcoffee set weather.city Istanbul`).

<p align="center">
  <img src="docs/media/keys.webp" alt="The key sheet with a search" width="90%">
</p>

## Every key

Everything works from the keyboard. Every window takes the keys as it opens;
Tab and Shift + Tab move between controls and the one in focus wears a thick
outline; Enter or Space presses it; arrows move in lists and grids; Ctrl + Tab
switches a window's tabs; Esc closes or goes back one step. Your own Hyprland
tweaks go in `~/.config/hypr/user.lua`.

<details>
<summary><b>All the keys</b> (the same list as Super + K and <code>hotcoffee keys</code>)</summary>

<!-- keys:start (made by `hotcoffee keys --markdown`; do not edit by hand) -->

**Apps**

| Keys | Action |
| --- | --- |
| Super + Enter | Terminal |
| Super + E | Files |
| Super + B | Browser |

**Windows**

| Keys | Action |
| --- | --- |
| Super + Q | Close window |
| Super + F | Fullscreen |
| Super + Shift + F | Maximize |
| Super + G | Float / tile |
| Super + J | Flip split |
| Super + arrows | Focus the window that way |
| Super + Shift + arrows | Move the window that way |
| Super + Ctrl + arrows | Resize the window |
| Super + left drag | Drag to move a window |
| Super + right drag | Drag to resize a window |

**Workspaces**

| Keys | Action |
| --- | --- |
| Super + 1…9, 0 | Go to workspace 1 to 10 |
| Super + Shift + 1…9, 0 | Send the window to workspace 1 to 10, empty or not |
| Super + Shift + Space | Send the window to a new, empty workspace |
| Super + Shift + Tab | Send the window to a workspace you pick (empty ones too) |
| Super + scroll down | Next workspace |
| Super + scroll up | Previous workspace |
| Super + S | Show / hide the scratchpad |
| Super + Shift + S | Send the window to the scratchpad |
| Super + D | Show / hide the test runs drawer |
| Super + Shift + D | Send the window to the test runs drawer |

**HotCoffee**

| Keys | Action |
| --- | --- |
| Super + T | Next theme |
| Super + Shift + T | Choose a theme (and its bar colour) |
| Super + W | Choose a wallpaper |
| Super + Shift + W | Next wallpaper |
| Super + A | Open / close the island |
| Super + Space | App launcher |
| Super + Shift + A | Party: your agents |
| Super + C | Calendar |
| Super + O | Quest log |
| Super + , | Settings |
| Super + N | Notification centre |
| Super + Tab | Overview: every workspace and its windows |
| Alt + Tab | Switch windows (keep Alt down, Tab again) |
| Alt + Shift + Tab | Switch windows, backwards |
| Super + I | Quick settings: Wi-Fi, Bluetooth, sound, night light |
| Super + U | Updates: what can be updated |
| Super + Shift + I | Network: Wi-Fi and Bluetooth in full, pairing |
| Super + V | Cinema PiP: small pinned window in a corner |
| Super + Shift + V | Clipboard history, pictures too, with pins |
| Super + P | Media: what is playing |
| Super + Shift + G | Games shelf |
| Super + Shift + M | Music effects on / off |
| Super + Shift + P | Projects |
| Super + Shift + C | School |
| Super + R | Read |
| Super + Shift + N | Quick note |
| Super + H | Focus timer: rounds of work and breaks |
| Super + Y | Snapshots: save and bring back window layouts |
| Super + Ctrl + 1…4 | Bring back the snapshot on that key |
| Super + K | This key sheet |
| Super + Shift + R | Reload config |

**Modes**

| Keys | Action |
| --- | --- |
| Super + M | Mode menu |
| Super + F1 | Normal mode |
| Super + F2 | Focus mode |
| Super + F3 | Zen mode |
| Super + F4 | Meeting mode |
| Super + F5 | Cinema mode |
| Super + F6 | Gaming mode |

**Screenshots**

| Keys | Action |
| --- | --- |
| Print | Screenshot of a region |
| Shift + Print | Screenshot of the screen |
| Ctrl + Print | Screenshot of a region, then draw on it |
| Alt + Print | Copy the text in a region |
| Super + X | Capture: screenshot, draw, copy text, record, colour |
| Super + Shift + X | Record the screen / stop recording |
| Super + . | Emoji |
| Super + Shift + . | Symbols: arrows, maths, money, kaomoji |
| Super + Ctrl + . | Colours: pick one, your palette, hex to rgb |

**Session**

| Keys | Action |
| --- | --- |
| Super + Shift + E | Power menu |
| Super + L | Lock the screen (once switched on in Settings) |
| Super + Shift + L | Lock, showing the agents board |

**Laptop keys**

| Keys | Action |
| --- | --- |
| Fn keys | Volume, brightness and media, as printed on them |

**Your call (Party) (inside the window)**

| Keys | Action |
| --- | --- |
| A | Allow |
| D | Deny |
| O | Open its terminal |

**Launcher (inside the window)**

| Keys | Action |
| --- | --- |
| > htop | Run a command |
| = 2*21 | Work it out |
| t name | Switch theme |
| a  | Jump to a running agent |
| c  | Start an agent |
| v  | Clipboard history; Shift+Del forgets one |
| e heart | Emoji; Enter copies it |
| s  | Capture: shots, drawing, text, colour, recording |
| w chess.com | Make a site an app: its own window, then in the launcher |
| ~/Videos/a.mp4 | A file or folder: open, show, run, copy; Tab fills in, Alt+Up goes up |

**Any window (inside the window)**

| Keys | Action |
| --- | --- |
| Esc | Close it |
| Space | Play / pause (Media) |
| Ctrl + Enter | Save (Quick note) |
<!-- keys:end -->

</details>

## Layout of this repo

```
brand.conf     the name, in one place
hypr/          Hyprland configuration (Lua)
shell/         the Quickshell interface (QML): bar, island, Party, launcher, windows
hub/           agent tracking and adapters, and the helpers behind the windows
library/       the games shelf
themes/        colour themes
bin/rice       the command line tool (installed as `hotcoffee`)
setup/         the installer (install.sh runs setup/wizard.py); uninstall.sh undoes it
greeter/       the login screen
presets/       Toolkit presets for agents
tests/         python3 -m unittest discover tests
```

## Credits

Wallpapers are downloaded from [wallhaven](https://wallhaven.cc) when you ask
for them and belong to their artists (each theme folder has a `SOURCES.txt`).
The Discord theme is built on [Midnight](https://github.com/refact0r/midnight-discord)
by refact0r. Built on [Hyprland](https://hyprland.org) and
[Quickshell](https://quickshell.org).

## License

[MIT](LICENSE)
