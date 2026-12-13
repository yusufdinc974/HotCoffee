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
| Retro look, 8 themes with drawn patterns | working: Hyprland, kitty, shell, wallpaper |
| Quickshell bar and island | first version |
| Wallpapers from wallhaven, downloaded on demand | working |
| Agents: live status in the island, border tint, the Party window with Your call | first version (Claude Code, Codex, plus a generic adapter) |
| Approve or deny agent requests from the desktop | first version (Claude Code, Codex) |
| Settings window | working: 15 pages, nearly everything is a setting |
| Capture and clipboard windows, focus timer, workspace snapshots | first version |
| Reading corner (comics, AO3), game mode on the NVIDIA card, launcher pickers | first version |

## Themes

HotCoffee has a retro look: flat windows with an ink outline, a striped title
bar and a hard shadow, plain mono text, pastel fills, and a desk behind the
windows that is either a drawn pattern or a wallpaper. Eight themes,
`hotcoffee theme list` shows them:

| Light | Dark |
| --- | --- |
| Lavender (graph paper), Sakura Milk (dots), Mint Soda (default, checks), Peach Soda (stripes), Classic Mono (fine checks) | Night Shift (grid), Amber Terminal (scan lines), Deep Sea (weave) |

A theme is one small JSON file in `themes/`: `ink` (outlines and text),
`paper` (window background), `shadow`, `title` (title bars), five `fills` for
windows, `desk` and `pattern` (what is behind the windows), `screen` and
`screen_text` (terminals and agent monitors), the state colours `accent`,
`working`, `needs` and `done`, a `mode` (`light` or `dark`) and a list of
wallhaven wallpaper ids. `bg`, `surface` and `text` repeat `desk`, `paper` and
`ink` for older parts of the shell. Drop your own into
`~/.config/hotcoffee/themes/`.

Behind the windows is the theme's wallpaper, or a drawn pattern (grid, dots,
checks, stripes, scan lines or weave, in the theme's colours). Both are in the
wallpaper picker (Super + W); from a terminal: `hotcoffee wallpaper pattern
dots`, or `hotcoffee set look.background pattern` (or `wallpaper`), also on
the Theme page of the settings. The pattern shows while a wallpaper is still being
downloaded. Wallpapers are not stored in this repo; they are downloaded from
wallhaven to `~/.local/share/hotcoffee/wallpapers/` and belong to their
artists.


### The theme picker

Super + Shift + T shows every theme along the bottom of the screen as a
little desk: its wallpaper, a window in its colours and its bar. Arrows look,
Enter puts it on, Esc closes; W jumps to the wallpapers. Super + T still
steps to the next theme.

**The bar's colour, per theme.** B in the picker (or the three buttons under
the row) chooses the bar for the theme you are looking at: the theme's own,
light, or dark, whatever the theme. Each theme remembers its choice. From a
terminal: `hotcoffee theme bar dark` (this theme) or `hotcoffee theme bar
light mint`.
## Agents

Agents report what they do through small adapters, and the desktop shows it:

- the island lists every session with a status light, and opens by itself when
  one needs you, with a button that jumps to its terminal
- the border of the agent's window takes its state colour (working, needs you, done)
- the Party window (Super + Shift + A) draws every agent as a little monitor
  in its own colour: a blinking cursor while it works, "?" when it needs you,
  "ok" when it is done, "!" when it stopped. Threads and helpers sit under
  their main agent as smaller monitors. It is a real window: drag its title
  bar, tile it, or leave it floating.
- when an agent asks before it does something, "Your call" sits on top of the
  Party: press A to allow, D to deny or O to jump to its terminal
- click a member to read its story; the tabs hold Today, Toolkit and Usage
- Today lists what finished, with a search over requests, projects and agents,
  and Yesterday, This week and All to look further back
- Usage counts tokens and time each time a request finishes: today, 7 or 14
  days, by agent and by project, plus how full each running agent's context
  is. Cost is an estimate at API list prices.
- "+ New agent" at the bottom of the Party (or `c ` in the launcher) opens the
  launch pad: pick Claude or Codex, the project folder, a fresh worktree if
  you like and a first prompt, and it starts in your terminal. Saved prompts
  can have blanks like `{file}`; `{project}`, `{branch}` and `{date}` fill in
  by themselves.

### Toolkit

The Toolkit tab shows what your coding agents can use in one project, or
everywhere: MCP servers, skills, plugins, hooks, subagents and instruction
files, each with a switch for Claude Code and one for Codex. Nothing is
written until you see the change as a diff and press Apply; a copy of every
file is kept first, so Undo puts it back.

Presets set up a project in one go: Godot game (the Godot MCP server and
GDScript conventions), Web app (a browser to try pages in, and a checklist
skill) and School writing. You can also save a project's current setup as a
preset of your own. From a terminal:

```
hotcoffee toolkit list
hotcoffee toolkit preset apply godot-game --project ~/games/mygame
hotcoffee toolkit undo
```

### Quests and the game layer

Super + O opens the Quest log. Anything can be a quest: type your own, and
whatever your agents are working on shows up as agent quests. On top sits
you, the operator: a level, the title it earned, XP towards the next one and
a streak of busy days. The bar shows the same in small.

XP only comes from real things: an agent finished a request (+10), you
answered its question (+5), you ticked off a quest (+20), a new busy day in a
row (+5). Levels unlock nothing but titles, from "Unpaid Intern" upwards,
and badges come from real milestones. Today and the Log tabs show what earned
what.

`hotcoffee game off` (or the switch in Settings, Agents) turns it into a plain
to-do list with no XP. From a terminal: `hotcoffee quest add water the plants`,
`hotcoffee quest done 3`, `hotcoffee quest list`, `hotcoffee game`.

### Modes

A mode is one keypress and changes gaps, animations, notifications and the
shell together. Super + M opens the mode menu (arrows or 1 to 6, Enter);
Super + F1 is Normal, and Super + F2…F6 switch a mode on, or back to Normal
when it is already on.

| Mode | Key | What changes | An agent needs you |
| --- | --- | --- | --- |
| Normal | Super + F1 | Everything on. | The island opens |
| Focus | Super + F2 | The bar becomes a thin line along the top, other windows dim, notifications wait. Optional timer. | A small mark on the line |
| Zen | Super + F3 | The window in front fills the screen; nothing else is drawn. | A soft glow around the edge |
| Meeting | Super + F4 | Notifications are silent, an "In a meeting" chip shows the microphone and camera, a floating call window stays on top. Nothing is recorded. | Shown when the meeting ends |
| Cinema | Super + F5 | No bar, no gaps, every window but the one in front dims. | A small toast |
| Gaming | Super + F6 | Blur, shadows and animations off, the wallpaper shuffle and music effects pause, nothing pops up. Starts Feral GameMode only if it is installed. Switches on by itself when a game opens ([Games](#games-on-the-nvidia-card-and-game-mode)). | Shown when you leave the mode |

`hotcoffee mode focus 25` runs Focus for 25 minutes; `hotcoffee mode` says
which one is on. A new session always starts in Normal.

### Wallpapers and the Auto theme

Super + W opens the wallpaper picker: the theme's six drawn patterns and its
pictures as a strip along the bottom of the screen, so a click shows one on the desktop before you
decide. "Get the rest" downloads the ones still missing, "Open the folder"
lets you add your own, and "Change it by itself" shuffles every few minutes.

The **Auto** theme makes its colours from the wallpaper you are looking at:
the desk, paper, ink, title bars and fills all follow the picture, while the
agent colours stay blue, pink and green so they can never be mixed up. Its
pictures are your own (in its folder) plus every theme's.

### GitHub

If you are signed in with `gh auth login`, the Quest log reads GitHub through
it, read-only (no token is stored anywhere): review requests, issues assigned
to you and your open pull requests become quests, your repositories are the
"worlds" in their own tab, your picture and contribution streak sit on the
operator card and Today shows the last twelve weeks. A pull request of yours
that gets merged gives +15 XP, an issue that gets closed +10; the first sync
only remembers what was already done. It syncs every ten minutes;
`hotcoffee github sync` does it now, `hotcoffee github off` turns it off.

### Calendar

Super + C (or a click on the clock) opens the Calendar: the month on the
left, the picked day on the right with a small form to add something (no
time means all day). It is plain .ics files through
[khal](https://github.com/pimutils/khal), kept in
`~/.local/share/hotcoffee/calendar/local/` with HotCoffee's own khal config,
so a khal setup you already have is left alone. Today's meetings show in the
Quest log, and one that was on the calendar before it ended counts as done
(+10 XP). Other calendars (Google, Nextcloud, any CalDAV) can be synced into
their own folder there with vdirsyncer; `hotcoffee cal sync` runs it.
From a terminal: `hotcoffee cal add 2026-12-14 15:00 16:00 Team sync`.

### When an agent needs you, stops, or finishes

- **Allow or Deny from the desktop.** When Claude Code or Codex asks for permission, the
  question appears on its cup, in its story and in the island with Allow and
  Deny buttons. Answering in the terminal still works: the buttons step aside
  as soon as you look at that terminal, and after five minutes.
  `hotcoffee set agents.approve false` turns the buttons off.
- **Errors and limits.** An agent that stops on a usage limit or a server error
  shows a worried face and says why in plain words.
- **Crashed or closed.** If an agent's terminal goes away in the middle of its
  work, it is shown as "stopped unexpectedly" for a while instead of vanishing.
- **Quiet.** An agent that has reported nothing for a while says so
  (`hotcoffee set agents.quiet_minutes 10`).
- **A soft chime** when an agent newly needs you or fails
  (`hotcoffee set agents.sound false`), and the island opens for a moment when
  one finishes (`hotcoffee set agents.show_done false`).
- **Many agents.** The counter and the studio scroll sideways when they fill up.
- **Today.** The "Today" button lists the requests your agents finished today,
  with how long each took.

- **Other machines** (experimental). `hotcoffee set agents.hosts "me@server"`
  shows the agents running on another machine that also has HotCoffee's
  `hotcoffee` tool and hooks. It follows that machine over your normal ssh
  login (key-based, no password prompt), so nothing listens on the network.
  Several hosts go in one comma-separated list. These agents can be watched
  but not answered from here.

![Allow or Deny, an error and a crash](docs/screenshots/agents-states.jpg)
![Today](docs/screenshots/agents-today.jpg)

Claude Code and Codex are connected through their hooks:

```sh
hotcoffee agent install claude-code     # adds hooks to ~/.claude/settings.json (a backup is kept)
hotcoffee agent install codex           # adds hooks to ~/.codex/hooks.json; run /hooks in Codex once to trust them
hotcoffee agent uninstall claude-code
```

Anything else can report with one command, so any agent or script can appear:

```sh
hotcoffee agent emit --agent my-bot --session run-1 --kind tool --tool shell --detail "npm test"
hotcoffee agent emit --agent my-bot --session run-1 --kind needs --detail "Deploy to production?"
hotcoffee agent emit --agent my-bot --session run-1 --kind done --detail "All green"
```

A new adapter is one small Python file in `hub/adapters/`.

## Launcher

Super + Space opens a search field at the top of the screen. Type to find an
app (the ones you open most come first), move with Up, Down or Tab, press
Enter to launch, Escape to close. A prefix changes what it does:

| Type | It does |
| --- | --- |
| `> htop` | runs a shell command |
| `= 12 * (3 + 4)` | works it out; Enter copies the answer |
| `t sak` | lists the themes; Enter switches |
| `a ` | lists the running agents; Enter jumps to that window |
| `c hotc` | starts an agent: New agent…, an agent in a project, or a saved prompt |
| `e heart` | emoji by name, the ones you used lately first; Enter copies it (Super + . opens it here) |
| `u arrow` | symbols: arrows, maths, money, punctuation, keys, Greek, box lines and kaomoji (Super + Shift + . opens it here) |
| `#` | colours: pick one from the screen, your palette, the theme's colours; type `#f80`, `rgb(255 136 0)` or `hsl(32 100% 50%)` to get all three forms (Super + Ctrl + .) |
| `s ` | capture: screenshots, drawing, copy text, pick a colour, record (Super + X opens it here) |
| `v ` | clipboard history, newest first; Enter copies it again, Shift + Delete forgets one (Super + Shift + V opens it here) |

In the colour list, Ctrl + P pins a colour and Shift + Delete forgets it.
Settings > Capture chooses whether emoji and symbols are only copied or also
typed into the window (that needs `wtype`), and the colour format.

![Colours in the launcher](docs/screenshots/launcher-colours.jpg)
![Symbols in the launcher](docs/screenshots/launcher-symbols.jpg)

How often each app was launched is kept in
`~/.local/state/hotcoffee/launcher.json`. From a script:
`hotcoffee launcher toggle`.

## Install

Needs Arch Linux with Hyprland 0.55 or newer (Lua config) and Python 3.

```sh
sudo pacman -S --needed hyprland kitty quickshell awww grim slurp wl-clipboard \
    brightnessctl playerctl pipewire wireplumber libnotify networkmanager \
    ttf-jetbrains-mono-nerd inter-font github-cli khal vdirsyncer noto-fonts-cjk
git clone https://github.com/yusufdinc974/HotCoffee
cd HotCoffee
./install.sh
```

`./install.sh` is a short wizard. It first lists the packages the desktop uses
and prints the one `pacman` command for whatever is missing (it does not
install those itself), then asks, with an answer already picked for every
question so Enter all the way works:

| Step | What it sets |
| --- | --- |
| Keyboard | `keyboard.layout`, `keyboard.variant` (your current layout is the default) |
| Screen | `look.scale`: Fit (by resolution, so a 1080p laptop stays at 100%), a percentage, or Hyprland's auto |
| Clock | `bar.clock24h` |
| Theme | `theme`: the eight themes, light then dark, plus Auto from the wallpaper |
| Bar | `bar.position`, `bar.shape`, with a small picture of each |
| Agents | which of Claude Code and Codex to wire up (only those found on PATH), `game.enabled` (the game layer), `agents.approve`, `agents.sound` |
| Apps | `apps.terminal`, `apps.files`, `apps.browser`, from what is installed; then which extra apps to install (Spotify, VS Code, Discord...), see [Apps that wear the theme](#apps-that-wear-the-theme) |
| Games | the launchers you use, kept under `setup.games` for now |
| Wallpapers | download the theme's wallpapers now, or later with `hotcoffee wallpaper fetch` |

Arrow keys or numbers move, Enter chooses, Left goes back, `q` leaves without
changing anything; the last screen shows everything before "Apply". Where
there is no real terminal (a pipe, a script) the same questions come as
numbered prompts.

Every answer is written to `~/.config/hotcoffee/settings.json` and remembered
under `setup.` in the same file with the same path (`setup.bar.position`), which
is what "Reset this page" in the settings window and `hotcoffee unset` return
to. `hotcoffee setup` asks again later; it only changes what you answer, so
everything you changed elsewhere stays.

Without questions:

```sh
./install.sh --layout tr --variant f --theme sakura --bar-position left --bar-shape capsule
./install.sh --yes          # ask nothing: what is already set, else what this machine has
./install.sh --dry-run      # print what would be written and changed, touch nothing
./install.sh --apps spotify,vscode,discord   # install these extra apps, ask nothing else
hotcoffee setup --scale 1.25 --clock 12
```

### What the installer touches

Nothing system-wide. Your other desktop stays on the login screen, and any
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
| `~/.local/share/hotcoffee/wallpapers/` | only if you choose to download wallpapers |
| `~/.claude/settings.json`, `~/.codex/hooks.json` | only for the agents you tick: hooks are added and a `.bak-<date-time>` copy is kept beside the file |
| the extra apps you tick | `sudo pacman -S --needed ...` runs in your terminal (pacman asks for your password); Vesktop and Claude go to `~/.local/share/hotcoffee/apps/`, Spicetify to `~/.spicetify/` |

`XDG_CONFIG_HOME`, `XDG_STATE_HOME` and `XDG_DATA_HOME` are respected.

### Uninstall

```sh
./uninstall.sh --dry-run    # print what would be removed and restored
./uninstall.sh              # remove the link, the entry file, the kitty include and the agent hooks; restore the backups
./uninstall.sh --purge      # also remove settings.json, the generated files and the wallpapers
```

Without `--purge` your settings stay, so installing again brings the same
desktop back. The backups, the repo folder and the packages are never removed.

## Use

### Without a mouse

Everything works from the keyboard. Every window and panel takes the keys as it
opens. Tab and Shift + Tab move between the buttons, switches and lists, and
the one in focus wears a thick outline in the theme's accent. Enter or Space
presses it. Arrows move in lists, filmstrips and sliders, and step a slider,
stepper or segmented choice (Page Up and Page Down jump ten steps). Ctrl + Tab
and Ctrl + Shift + Tab (or Ctrl + Page Down / Page Up) switch a window's tabs,
or the pages of Settings. Settings needs only the arrows: Up and Down pick a page in
the list on the left, Right goes into it, then the arrows move to the nearest
control in that direction (Left and Right also change a slider, switch or
choice). Left with nothing further left goes back to the list.
Every other window works the same way: its tabs along the top take the focus
when it opens, Left and Right pick a tab, Down goes in, the arrows move between
the things inside, and Up with nothing above goes back to the tabs. In the
calendar, Page Up and Page Down change the month. Esc closes or goes back one step. In quick settings
the arrows change a level, Enter mutes it, Right opens a tile's list.

Super + K opens the key sheet (Super + / works too on US keyboards): every key below, with a search. It is read from
`hypr/modules/binds.lua`, so it always matches what the keys do; `hotcoffee keys`
prints it in a terminal.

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
| Super + 1…9 | Go to workspace 1 to 9 |
| Super + Shift + 1…9 | Move the window to workspace 1 to 9 |
| Super + scroll down | Next workspace |
| Super + scroll up | Previous workspace |
| Super + S | Show / hide the scratchpad |
| Super + Shift + S | Send the window to the scratchpad |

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

**Any window (inside the window)**

| Keys | Action |
| --- | --- |
| Esc | Close it |
| Space | Play / pause (Media) |
| Ctrl + Enter | Save (Quick note) |
<!-- keys:end -->

```sh
hotcoffee theme list
hotcoffee theme sakura
```

Your own Hyprland tweaks go in `~/.config/hypr/user.lua`.

## Media and Games

Super + P opens the Media window: what is playing, large, with its cover (or
a cassette when the player has none), a progress line you can click, the
controls and stacked level bars (real ones when `cava` is installed). On the
right: every open player, what comes next when the player says, and music or
video apps to start, YouTube Music in your browser among them. The window
takes the colour of the album cover; `hotcoffee set media.artColours false`
keeps the theme's.

### Music effects

While a song plays, the desktop moves with it (Settings > Music, or
`hotcoffee music on|off|toggle`, Super + Shift + M):

- a band of sound levels along the bottom (or top) of the screen, behind
  your windows: stacked hi-fi blocks, plain bars, or thin stems with falling
  peaks, in the theme's colour, its pastel fills, or the album cover's colour;
- a small level meter in the island in front of the song, or as a chip in
  the bar;
- the beat: the bar's and the island's hard shadows jump on each kick;
- a "Now playing" card that slides in from a corner when the song changes
  (a click opens Media);
- a record made from the song's cover, on the desktop: a picture disc with
  the cover printed on it, or the cover as a sleeve that the record slides
  out of; it turns while the song plays, stops when you pause, and goes away
  when the player stops.

The levels come from `cava`, and only while something plays and an effect
shows them; with nothing playing nothing runs. Game and cinema modes pause
the effects. `hotcoffee music demo` plays made-up levels so you can see the
effects with the music off.

The Games tab (Super + Shift + G) is one shelf for Steam, Heroic, Lutris,
Prism Launcher and apps in the Game category: covers, newest played first,
a chip per launcher and a search. A click starts the game through its own
launcher, and switches to Gaming mode first (`hotcoffee set games.gameMode
false` to skip that). From a terminal: `hotcoffee games` and
`hotcoffee games launch steam:620`.

### Games on the NVIDIA card, and game mode

On a laptop with Intel graphics and an NVIDIA card, the desktop stays on Intel
(cooler, quieter, longer battery) and games from the shelf start on NVIDIA
through PRIME render offload. `hotcoffee gpu` shows the card, how busy and warm
it is and what is using it; `hotcoffee gpu run <app>` starts anything else on it.
Steam passes its own choice to its games, so when Steam is already open you get
a notice with the launch option to paste into the game's properties.

Game mode also switches on by itself: when a Steam game, gamescope, or a window
whose class you list opens, the desktop goes to Gaming, and back to Normal
when the last one closes. A mode you picked by hand stays until you change it.
While you play, music effects, the wallpaper shuffle and blinking lamps pause,
and pop-ups wait in the centre (urgent ones still show unless you say no).
All of it is on Settings > Games.

![Settings, Games](docs/screenshots/settings-games.jpg)

## Projects, layouts and Godot

Super + Shift + P shows a card per git repository, the last one you touched
first: branch, last commit, uncommitted changes. From a card:

- **Code** opens the project on an empty workspace: your editor on the big
  side (`apps.editor`, else VS Code, Codium or Zed, else `$EDITOR` in a
  terminal) and two terminals in the folder beside it.
- **Web** opens your browser with a terminal at its side.
- **+ Agent** opens the launch pad for that folder; **Toolkit** opens its
  Toolkit.

Folders with a `project.godot` get a Godot card: the game's name and icon, the
Godot version (and C#), the main scene, **Run** (plays the main scene) and
**Godot** (the editor large, a terminal beside it). The Toolkit's "Godot game"
preset adds the Godot MCP server. From a terminal: `hotcoffee layout code`,
`hotcoffee layout godot ~/games/mygame`, `hotcoffee godot run`.

## School, Read and Quick note

**School** (Super + Shift + C): today's classes as a timetable and the week
ahead, from your calendar, with Teams (teams-for-linux, else the web app),
your notes, Meeting mode and the Calendar one click away.

**Reading corner** (Super + R): the PDFs, EPUBs, comics (CBZ, CBR) and saved
AO3 works in `~/Books`, `~/Documents` and `~/Downloads`, with how far you got
in each. A daily pages goal is a quest in the Quest log, and finishing a book
earns XP; only new pages count, in any reader (Zathura's own bookmarks are
read too). Comics and AO3 works open in HotCoffee's own reader in the theme's
colours: Left and Right turn pages (right to left for manga, R switches), +
and - change the text size. Paste an AO3 link and press Enter to keep the work
as a file you can read offline. PDFs and EPUBs open in Sioyek, Zathura or
Foliate. Settings > Reading has the goal, the shelves and the reader's look.

![The reading corner](docs/screenshots/reading.jpg)

**Focus timer** (Super + H): Pomodoro rounds and breaks for a quest from the
Quest log. A round turns on do not disturb and Focus mode (and turns off only
what it turned on), and every finished round puts a tomato on the quest and
earns XP. P pauses, N skips to the next part, M adds five minutes, S stops.
Lengths, rounds before the long break, the sound and the bar chip are on
Settings > Focus. From a
terminal: `hotcoffee focus start --quest 2`, `hotcoffee focus status`.

![The focus timer](docs/screenshots/focus.jpg)

**Workspace snapshots** (Super + Y): save the windows open now under a name
and bring them back later, each to its own workspace, terminals in their
folders. Put a snapshot on a number and Super + Ctrl + 1…4 brings it back in
one key; one can also come back at login. Windows that are already open are
reused (Settings > Windows). From a terminal: `hotcoffee snap save school`,
`hotcoffee snap restore school`, `hotcoffee snap slot school 1`.

![Workspace snapshots](docs/screenshots/snapshots.jpg)

**Quick note** (Super + Shift + N): a small ruled sheet over anything. Ctrl +
Enter saves it under a time stamp in `Inbox.md` in your notes folder
(`~/Notes`; point `notes.folder` at your Obsidian vault and the notes show up
there). From a terminal: `hotcoffee note add "ask about the deadline"`.

## Settings

Super + , opens the settings window: theme and wallpaper, the bar, the agents,
windows (gaps, border, corners, opacity, shadow, blur, animations, the terminal),
music effects, the focus timer, reading, games, capture and the clipboard,
the system (when the screen dims and sleeps, battery warnings, night light,
pop-ups, wallpaper shuffle, weather), battery, lock and login, backup and the
keyboard layout. Windows start with
no gaps, so they use the whole screen.
Each page has a "Reset this page" button that brings its defaults back.

The window is only a friendly face for one file,
`~/.config/hotcoffee/settings.json`. Edit the file by hand or from a terminal
and the desktop follows at once:

```sh
hotcoffee set bar.height 40            # numbers and true/false are stored as such
hotcoffee set look.gaps_out 20 look.rounding 8    # several at once
hotcoffee unset bar.height             # back to the default
hotcoffee settings                     # open or close the window
hotcoffee settings windows             # open it on a page
```

| Keys | What they change |
| --- | --- |
| `theme` | the colour theme |
| `bar.position`, `bar.shape` | where the bar sits and its shape (see Bar layouts) |
| `bar.height`, `bar.margin`, `bar.radius`, `bar.workspaces`, `bar.clock24h` | the chips and the island |
| `look.scale` (`fit`, `auto` or a number such as `1.25`), `look.gaps_in`, `look.gaps_out`, `look.border`, `look.rounding`, `look.blur`, `look.animations` | windows |
| `look.opacity`, `look.opacity_inactive` (percent), `look.shadow` | how solid the focused and other windows are, the hard shadow |
| `look.terminal_opacity` (percent), `look.terminal_padding` | the terminal's background and the space around its text |
| `look.blur_strength`, `look.backdrop_dim` (percent, 10 and 75) | how blurred, and how darkened (or lightened behind a light terminal), the desktop looks through a see-through terminal or window; 0 is a clear, untouched view |
| `look.terminal_font_size` (points) | the terminal's text size; its colours are always kept readable against its background, and a see-through terminal gets blur behind it |
| `look.focus_follows_mouse` | on by default; off keeps the keys with the window you clicked. Either way a shell pop-up (Settings, the launcher, menus) and a floating dialog keep the keys while the mouse rests elsewhere |
| `look.tint_terminal`, `look.tint_shell`, `look.tint_apps` (percent) | how strong the theme's colours are in the terminal, the desktop and GTK/Qt apps: 100 as made, 0 grey |
| `idle.dim`, `idle.off`, `idle.suspend` (seconds, 0 never), `idle.suspendOnAC` | when the screen dims, turns off and the laptop sleeps |
| `power.batteryLow`, `power.batteryCritical`, `night.temperature`, `notifications.timeout` | warnings, night light warmth, pop-up seconds |
| `wallpaper.shuffle_minutes`, `weather.city`, `bar.tray`, `bar.system`, `media.artColours`, `games.gameMode` | everything else on the System and Bar pages |
| `music.effects`, `music.desktop` (`bottom`, `top`, `off`), `music.style` (`blocks`, `bars`, `peaks`), `music.height` (percent), `music.intensity` (percent), `music.colour` (`theme`, `fills`, `cover`), `music.meter` (`island`, `bar`, `off`), `music.pulse`, `music.card` (a corner or `off`), `music.fps` (15, 24 by default, 30, 60), `music.record` (a corner or `off`), `music.record_style` (`picture`, `sleeve`), `music.record_size` (px) | the music effects (Settings > Music) |
| `keyboard.layout`, `keyboard.variant` | the keyboard |

### Bar layouts

The bar can sit on any edge and take one of six shapes. This is separate from
the colour theme, and it changes at once, without a restart:

```sh
hotcoffee set bar.position left                    # top (default), bottom, left, right
hotcoffee set bar.shape capsule                    # strip (default), island, segmented, pill, capsule, line
hotcoffee set bar.position bottom bar.shape pill   # a dock
hotcoffee unset bar.position bar.shape             # back to the chips and the island at the top
```

| Shape | What it looks like |
| --- | --- |
| `island` | a chip at each end and the island between them |
| `strip` | a classic bar from edge to edge (a rail on the left or right) |
| `segmented` | floating pieces: workspaces, island, network, volume, battery, clock |
| `pill` | one floating pill in the middle, like a dock |
| `capsule` | a rounded bar with a gap all around it |
| `line` | a thin line of colour: workspaces, agents, volume and battery; the island opens from its middle |

On the left or right the workspaces stack, the clock reads hours over minutes
and the island unfolds sideways. `bar.height` is then the bar's width.
Windows always keep clear of the bar.

### Lock screen and power menu

**Power menu** (Super + Shift + E, or `hotcoffee power`): Lock, Log out,
Suspend, Restart, Shut down. Arrows or Tab move, Enter chooses, Escape closes.
Log out, Restart and Shut down ask for a second press. `hotcoffee set
power.lockOnSuspend true` locks the screen before suspending.

**Lock screen** (Super + L, or `hotcoffee lock`): a retro panel on the
wallpaper with the time and a password field. **Agents watch** (Super + Shift
+ L, or `hotcoffee lock watch`) is for leaving the laptop on the table: it is
locked like the plain one, but shows a board of your agent sessions (state,
how long, what kind of step) so you can see from across the room that the work
goes on. It never shows prompts, files or output. While an agent works the
laptop does not sleep (`power.agentsKeepAwake`), and nothing is interrupted.
Left / Right switch between the two views, Up / Down scroll the board.
Settings, Lock & login has the mode, the backdrop and a "Try your password" check.
The password is checked by PAM with the `login`
service (`hotcoffee set lock.pamService <name>` picks another file from
`/etc/pam.d`).

**Safety.** The lock screen is switched off until you run
`hotcoffee set lock.enabled true`. A lock screen that cannot check your password locks you out, so
try it in a nested session before you rely on it: run `Hyprland` from a
terminal inside your session, press Super + L in that window and unlock it
with your password. If the real session ever gets stuck: Ctrl + Alt + F3, log
in, and run `loginctl terminate-user $USER` (this ends the session; unsaved
work is lost). Wrong passwords count towards the system's usual limit (three
in a row lock the account for ten minutes on a stock Arch install).

For trying things without consequences, start the shell with
`HOTCOFFEE_DRY_RUN=1`: the power menu then only logs its command, and
`qs -p <repo>/shell ipc call lock unlock` releases the lock.

### Login screen, boot splash, VPN, network, battery, updates, backup, privacy

- **Login screen** (`hotcoffee greeter`): a themed greetd greeter run in `cage`,
  with an `agreety` text login 20 seconds later if it fails. `hotcoffee greeter
  install` prints the sudo steps; `greeter test` tries it on tty 7 first,
  and `greeter enable` only after that works.
- **Boot splash** (`hotcoffee splash`): a Plymouth theme drawn from the HotCoffee
  theme (a steaming cup). `splash preview` shows it in a window; `install`,
  `test` and `enable` print the sudo steps.
- **VPN** (`hotcoffee vpn status|list|up|down|toggle|import <file>`): WireGuard
  and OpenVPN through NetworkManager, a tile and a list in quick settings, a
  shield in the bar. Mullvad's or Proton's own app shows up there too.
- **Network window** (Super + Shift + I): Wi-Fi and Bluetooth in full, with
  hidden networks, forgetting, and a pairing helper that shows the PIN.
- **Battery** (`hotcoffee battery`, Settings, Battery): health, a charge
  limit where the firmware has one, an unplug reminder, and a power profile
  for battery and one for the charger.
- **Updates** (Super + U, `hotcoffee updates check|status|apply`): pacman,
  Flatpak and HotCoffee itself, and a sign when a restart is due.
- **Backup** (`hotcoffee backup now|list|restore|auto`, Settings, Backup):
  settings, quests, calendar and more in one file, made daily by itself.
- **Privacy**: a red sign in the bar while an app uses the microphone, the
  camera or shares the screen; quick settings names the app.
- **Quiet hours** (`hotcoffee dnd plan 22:00 07:00 [daily|weekdays|weekends]`,
  Settings, System): do not disturb switches on and off by itself, with a bell
  in the bar while it holds pop-ups. Switching it by hand in between is kept
  until the next start or end.

### Screenshots, drawing, text, colours and recording

| Keys | What happens |
| --- | --- |
| Print | draw a box: saved to `~/Pictures/Screenshots` and copied; the notice has **Draw on it** and **Open** |
| Shift + Print | the screen you are on |
| Ctrl + Print | draw a box, then draw on it in `satty` (arrows, boxes, text, blur); Enter saves and copies |
| Alt + Print | draw a box around some words: their text is copied (`tesseract`, English plus any other language pack you install) |
| Super + X | the Capture window: a region, a window or the screen, a timer, sound for recordings, and the last shots (Enter opens, E draws on it, Del bins it) |
| Super + Shift + X | record the screen you are on, with its sound, to `~/Videos/Recordings`; again to stop, or click the red REC in the bar |

What happens after a shot (a notice, straight to drawing, open it, or nothing),
the folders, recording quality, frame rate and sound are on Settings > Capture.

![The capture window](docs/screenshots/capture.jpg)

**Clipboard history** (Super + Shift + V): what you copied, text and
pictures, with a search and a preview. Enter copies it again, Ctrl + P pins
it (pins survive clearing), Shift + Delete forgets it. How much it keeps, and
whether pictures count, is on Settings > Capture. From a terminal:
`hotcoffee clip list`, `hotcoffee clip pin <id>`.

![Clipboard history](docs/screenshots/clipboard.jpg)

From a terminal: `hotcoffee shot region|screen|window|draw|text|color`, `hotcoffee
shot draw <picture>`, `hotcoffee record [--region] [--no-audio]`. Recording
uses `gpu-screen-recorder`. On Intel without `intel-media-driver` it
encodes on the processor, which works but runs warmer: `sudo pacman -S
intel-media-driver` lets the graphics chip do it.

### Weather and system numbers

The bottom of quick settings shows the weather, the processor's load and
temperature, and the memory in use. Two more chips can go in the bar:

- **Weather** is off until you name a city: `hotcoffee set weather.city
  Istanbul` (add `weather.units fahrenheit` if you like). It comes from
  Open-Meteo, a free service without an account; only the city name and its
  coordinates are sent. `hotcoffee weather` prints it.
- **CPU, memory and temperature**: `hotcoffee set bar.system true`.

### Overview and Alt + Tab

**Super + Tab** shows workspaces 1 to 9 side by side, each with its windows
where they are. Click a window to go to it, click a workspace to go there, or
drag a window onto another workspace to send it there. Arrows and Enter, or a
number key, work too.

**Alt + Tab** shows the open windows, the most recently used first. Keep Alt
down and press Tab to move along (Shift + Tab goes back), then let go of Alt.
Esc leaves everything as it was.

### Apps in the theme's colours

Changing the theme also colours GTK apps (Files, Settings, most GNOME and GTK
apps, through `adw-gtk-theme` and libadwaita's colour names) and Qt apps
(through `qt6ct`), and switches them between light and dark with the theme.
Open apps pick up the colours when they start again. The files are
`~/.config/gtk-3.0/gtk.css`, `~/.config/gtk-4.0/gtk.css` and
`~/.config/qt6ct/`. A file of yours that was already there is kept next to
it as `<name>.hotcoffee-backup`, and `uninstall.sh` puts it back.
`hotcoffee set look.app_colours false` leaves your apps alone.

### Apps that wear the theme

The installer offers these as checkboxes (`hotcoffee apps list` shows them,
`hotcoffee apps install spotify vscode` installs some later). Every one that
is installed is recoloured whenever the theme changes, at the strength of
Settings > Theme > Apps (`look.tint_apps`):

| App | Installed from | How it follows the theme |
| --- | --- | --- |
| Spotify | `spotify-launcher`, plus Spicetify from its GitHub releases | live: a small Spicetify extension swaps the new colours in. Start Spotify once, then `hotcoffee apps setup spotify` |
| VS Code | `code` (Code - OSS) | live: `workbench.colorCustomizations` in its `settings.json` |
| Discord | Vesktop, from its GitHub releases (checked against GitHub's sha256) | live: `~/.config/vesktop/themes/hotcoffee.theme.css`, built on Midnight by refact0r |
| Obsidian | `obsidian` | live: a CSS snippet in every vault, switched on for you |
| Firefox | `firefox` | from its next start: `userChrome.css` in every profile |
| Zathura (PDF) | `zathura`, `zathura-pdf-mupdf` | every new window; Ctrl + R recolours the page too |
| mpv | `mpv` | every new window: OSD and controls |
| btop | `btop` | from its next start |
| cava | `cava` | live |
| LibreOffice, OBS Studio | `libreoffice-fresh`, `obs-studio` | through the GTK and Qt colours above |
| Chess.com | a web app on your Firefox (below) | the site's own look |
| Claude | Anthropic's own Linux package (their signed apt repository: key fingerprint, signed `Release` and sha256s checked), unpacked to `~/.local/share/hotcoffee/apps/claude-desktop`; no password needed | light or dark with the theme; its colours are Anthropic's own and cannot be changed |
| Steam | `steam` (needs multilib) | not themed: Steam draws its own look |

Claude runs as a native Wayland window on the GPU the desktop uses
(extra Electron flags go in `~/.config/claude-desktop-flags.conf`). Anthropic
does not update it by itself on Linux: the update check (Super + U) lists a
new version and `hotcoffee apps install claude` fetches it. Its Cowork tasks
run in a small QEMU machine that needs system packages:
`hotcoffee apps cowork` prints the one command for that.

Any site can become an app: in the launcher (Super + Space) type `w` and its
address (`w chess.com`, or `w My Chess https://chess.com`) and press Enter;
typing an address straight into the launcher offers the same, and "Add a web
app" is listed there too. From a terminal: `hotcoffee webapp add "Name" https://site`.
It goes in the launcher with the site's icon. It opens in its own window with
no tabs or address bar, as its own Firefox profile, so its sign-in stays
apart from your browser (`webapp list`, `webapp remove <id>`). Inside: Alt +
Left / Right for back and forward, F5 to reload. Its pages wear the theme: a see-through
layer gives every colour on the page the theme's hue (light and dark stay as
the site made them; pictures are tinted too). Open web apps change colour the
moment the theme changes: the layer's colour is one pixel streamed from a tiny
HotCoffee server on 127.0.0.1 (`hub/tintserver.py`), so nothing runs inside
the page and the browser is not remote-controlled. How strong it is: Settings > Theme > Colour over web apps
(`look.tint_webapps`, 15 % to start), live. One app can have its own:
`hotcoffee webapp tint <id> 25`, `... on` (back to the setting) or `... off`
(the site as it is).

`hotcoffee apps theme` recolours them by hand. Files of yours that have to
change (VS Code's `settings.json`, `zathurarc`, `mpv.conf`, cava's config,
`userChrome.css`) are copied once to `<name>.hotcoffee-backup`, only our keys
or one include line are added, and `uninstall.sh` puts them back.

### Quick settings

Super + I, or a click on the network or battery in the bar, opens a panel
under the bar: tiles for **Wi-Fi**, **Bluetooth**, **Do not disturb**, **Night
light**, **Keep awake** and the **Microphone**, the **power profile** (Saver,
Balanced, Performance; needs `power-profiles-daemon`), and block sliders for
the speaker, the microphone and the screen brightness. Click or drag along the
blocks, or scroll on them.

The mouse wheel over the volume in the bar turns it up or down, 5% a notch
(Settings > Bar, Volume step); a click mutes it.

The arrow on the Wi-Fi tile lists the networks around you: click one to join
it (a new one with a lock asks for its password right there), click the one
you are on to leave it. The Bluetooth arrow lists your devices and looks for
new ones: click a new one to pair it (it connects once paired), a paired one
to connect, a connected one to disconnect. The device name under a slider
lists the speakers or microphones; click one and the sound goes there.

**Night light** warms the screen with `hyprsunset`: `hotcoffee night toggle`,
or `hotcoffee night 3500` for a warmer one (it remembers the number, and comes
back on with the next session if it was on).

**Keyboard layouts:** with more than one (`hotcoffee set keyboard.layout us,tr`)
the bar shows the one in use; a click switches to the next.

### Idle, keep awake and the everyday helpers

A bare Hyprland starts nothing in the background. HotCoffee starts these with
the session, each only when its package is installed (`hotcoffee helpers`
shows which run, and prints the `pacman` line for the missing ones):

| Helper | Package | What it does |
| --- | --- | --- |
| Password prompts | `hyprpolkitagent` | apps that need root (disks, printers, updaters) can ask for your password |
| Idle | `hypridle` | dims the screen after 4 minutes, turns it off after 8, sleeps after 20 on battery |
| Clipboard history | `cliphist` | keeps what you copy, text and pictures: `v ` in the launcher |
| Copies that last | `wl-clip-persist` | copied text survives closing the app it came from |
| USB drives | `udiskie` | mounts a stick when you plug it in, with a notice |

Idle never locks the screen, unless you switched the lock on yourself. A
playing video keeps the screen on. Plugged in, the laptop dims and turns the
screen off but does not sleep. Change the steps in seconds (0 means never):
`hotcoffee set idle.dim 300 idle.off 600 idle.suspend 1800`, or
`hotcoffee set idle.suspendOnAC true`; `hotcoffee idle disable` turns it all off.

**Keep awake** (`hotcoffee awake toggle`) stops dimming, screen off and sleep
until you switch it off again; a coffee cup in the bar says it is on, and a
click on it switches it off.

**Battery:** a notice at 15% and an urgent one at 7%, once each per discharge
(`hotcoffee set power.batteryLow 20 power.batteryCritical 5`).

**Tray:** apps such as Steam, Discord or Teams put their icon in the bar.
Left click opens the app, right click its menu. `hotcoffee set bar.tray false` hides them.

## Notifications and the volume pill

The shell is the desktop's notification daemon, so nothing else (dunst, mako)
is needed. New notifications pop up under the status chip, four at a time:
point at one to keep it, click to open or dismiss it. Urgent ones get a
coloured outline and stay until you deal with them. Everything you have not
dismissed waits in the notification centre (Super + N), grouped by app, with
"Clear all" and a Do-not-disturb switch. While that is on, only urgent
notifications pop up; the rest go straight to the centre.

```sh
hotcoffee notify toggle            # also: open | close | clear | dnd on | dnd off
hotcoffee set notifications.timeout 8     # seconds a pop-up stays (default 6)
notify-send "Hello" "from the terminal"
```

Changing the volume or the screen brightness shows a small pill at the bottom
of the screen for a moment. On a machine with several backlights, pick one with
`hotcoffee set osd.backlight /sys/class/backlight/<name>`.

## Layout of this repo

```
brand.conf     the name, in one place
hypr/          Hyprland configuration (Lua)
shell/         the Quickshell interface (QML): bar chips, island, launcher, Agents view, notifications
hub/           agent session tracking and the per-agent adapters
themes/        colour themes
bin/rice       the command line tool (installed as `hotcoffee`)
install.sh     per-user installer (the wizard is setup/wizard.py); uninstall.sh undoes it
tests/         unit tests: python3 -m unittest discover tests
```

## License

MIT
