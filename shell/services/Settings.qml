pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Layout settings from ~/.config/<id>/settings.json, with defaults.
Singleton {
    id: root

    readonly property string riceId: Quickshell.env("RICE_ID") || "hotcoffee"
    readonly property string path:
        (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/" + riceId + "/settings.json"

    property var all: ({})
    readonly property var bar: all.bar ?? ({})

    readonly property int barHeight:  bar.height ?? 28     // thickness of chips and island
    readonly property int barMargin:  bar.margin ?? 6      // gap to the screen edge
    readonly property int barRadius:  bar.radius ?? 0      // square, in the retro look
    readonly property int workspaces: bar.workspaces ?? 9
    readonly property bool clock24h:  bar.clock24h ?? true
    readonly property int volumeStep: Math.max(1, Math.min(20, bar.volume_step ?? 5))   // % per wheel notch on the bar
    // Sound by app: a slider for each app playing sound, in Quick settings
    readonly property var sound: all.sound ?? ({})
    readonly property bool soundApps: sound.apps ?? true
    readonly property int soundAppRows: Math.max(2, Math.min(10, sound.app_rows ?? 4))   // shown before it scrolls
    // Bar layout: which edge it sits on and what it looks like there
    readonly property string barPosition: ["top", "bottom", "left", "right"].includes(bar.position) ? bar.position : "top"
    // Media (what is playing) and Games (your library) are windows
    readonly property var media: all.media ?? ({})
    readonly property bool mediaArtColours: media.artColours ?? true   // tint the window with the album cover
    // Music effects: what moves while a song plays (see shell/music). All of them
    // read the same cava levels, which only run while music plays.
    readonly property var music: all.music ?? ({})
    readonly property bool musicEffects: music.effects ?? true                          // the master switch
    function pick(value, choices, fallback) { return choices.includes(value) ? value : fallback }
    readonly property string musicMeter: pick(music.meter, ["island", "bar", "off"], "island")     // small level meter
    readonly property string musicDesktop: pick(music.desktop, ["bottom", "top", "off"], "bottom") // big one behind the windows
    readonly property string musicStyle: pick(music.style, ["blocks", "bars", "peaks"], "blocks")
    readonly property int musicHeight: Math.max(5, Math.min(60, music.height ?? 22))   // desktop visualiser, % of the screen
    readonly property real musicIntensity: Math.max(10, Math.min(100, music.intensity ?? 60)) / 100
    readonly property bool musicPulse: music.pulse ?? true                              // outlines and shadows kick on the beat
    readonly property string musicCard: pick(music.card, ["top-right", "bottom-right", "bottom-left", "top-left", "off"], "bottom-right")
    // a record player on the desktop, with the cover as the label: a corner or off
    readonly property string musicRecord: pick(music.record, ["bottom-left", "bottom-right", "top-left", "top-right", "off"], "bottom-left")
    readonly property string musicRecordStyle: pick(music.record_style, ["picture", "sleeve"], "picture")   // picture disc, or out of its sleeve
    readonly property int musicRecordSize: Math.max(120, Math.min(420, music.record_size ?? 220))
    readonly property string musicColour: pick(music.colour, ["theme", "cover", "fills"], "theme")
    readonly property int musicFps: pick(music.fps, [15, 24, 30, 60], 24)   // 24: smooth enough, light on the laptop
    readonly property bool musicNeedsLevels: musicMeter !== "off" || musicDesktop !== "off" || musicPulse
    // game and cinema modes want every frame for themselves
    readonly property bool musicPausedByMode: effectsPaused || mode === "cinema"
    readonly property var games: all.games ?? ({})
    readonly property bool gamesGameMode: games.gameMode ?? true    // switch to game mode before a game starts
    readonly property bool gamesAuto: games.auto ?? true            // a game window opening switches to game mode
    readonly property bool gamesUrgent: games.urgent ?? true        // urgent pop-ups still show over a game
    readonly property bool gamesPauseEffects: games.pause_effects ?? true
    // more game windows to watch for, by class; * matches anything ("minecraft*, osu!")
    readonly property var gamesClasses: String(games.classes ?? "").split(",").map(c => c.trim()).filter(c => c !== "")
    // game mode: music effects, the wallpaper shuffle and blinking lamps stop
    readonly property bool effectsPaused: mode === "game" && gamesPauseEffects
    readonly property string barShape: ["island", "strip", "segmented", "pill", "capsule", "line"].includes(bar.shape) ? bar.shape : "strip"
    readonly property bool barVertical: barPosition === "left" || barPosition === "right"
    // how much of that edge windows must keep free
    readonly property int barZone: barShape === "line" ? 4 : barShape === "strip" ? barHeight : barHeight + barMargin

    // Behind the windows: the theme's wallpaper, or its drawn pattern (also while no wallpaper is downloaded)
    readonly property string background: (all.look ?? ({})).background === "pattern" ? "pattern" : "wallpaper"

    // The game layer (XP, levels, titles, badges). Off: plain names and no XP.
    readonly property bool game: (all.game ?? ({})).enabled ?? true
    // GitHub through the signed-in gh, read-only
    readonly property bool github: (all.github ?? ({})).enabled ?? true

    readonly property var agents: all.agents ?? ({})

    readonly property string agentsChildren: agents.children ?? "folded"   // folded | open: threads and helpers

    readonly property int agentsQuietMinutes: agents.quiet_minutes ?? 10   // working but silent this long: "quiet"
    readonly property bool agentsSound: agents.sound ?? true               // a chime when an agent needs you or fails
    readonly property var agentsHosts: String(agents.hosts ?? "").split(",").map(h => h.trim()).filter(h => h !== "")   // other machines to watch over ssh
    readonly property bool agentsShowDone: agents.show_done ?? true        // the island opens briefly when one finishes
    readonly property bool lockEnabled: (all.lock ?? ({})).enabled ?? false             // off until you have tried your password once
    readonly property string lockPamService: (all.lock ?? ({})).pamService ?? "login"   // a file in /etc/pam.d
    readonly property var lockCfg: all.lock ?? ({})
    readonly property string lockMode: pick(lockCfg.mode, ["auto", "watch", "plain"], "auto")      // auto: the agents board while any agent is busy
    readonly property string lockBackdrop: pick(lockCfg.backdrop, ["wallpaper", "pattern"], "wallpaper")
    readonly property bool lockShowProjects: lockCfg.showProjects ?? false   // project names on the board (off: "Claude 1", "Codex 2")
    readonly property bool lockKeepAwake: (all.power ?? ({})).agentsKeepAwake ?? true   // no sleep while agents work
    readonly property bool lockScreenOn: lockCfg.screenOn ?? true            // ... and the board stays on screen
    readonly property bool lockOnSuspend: (all.power ?? ({})).lockOnSuspend ?? false    // lock before Suspend
    readonly property var kbLayouts: String((all.keyboard ?? ({})).layout ?? "us").split(",").map(l => l.trim()).filter(l => l !== "")
    readonly property string weatherCity: String((all.weather ?? ({})).city ?? "").trim()       // "" keeps weather off
    readonly property bool barSystem: (all.bar ?? ({})).system ?? false                 // CPU, memory, temperature in the bar
    readonly property int batteryLow: (all.power ?? ({})).batteryLow ?? 15              // percent: a notice
    readonly property int unplugAt: (all.power ?? ({})).unplugAt ?? 0                   // percent: "unplug now" while charging (0 off)
    readonly property string profileOnBattery: (all.power ?? ({})).profileOnBattery ?? "keep"   // keep | saver | balanced | performance
    readonly property string profileOnAC: (all.power ?? ({})).profileOnAC ?? "keep"
    readonly property int batteryCritical: (all.power ?? ({})).batteryCritical ?? 7     // percent: an urgent one
    readonly property bool barUpdates: (all.bar ?? ({})).updates ?? true                 // a box with a count while updates wait
    readonly property bool barVpn: (all.bar ?? ({})).vpn ?? true                         // a shield in the bar while a VPN is on
    readonly property bool trayShown: (all.bar ?? ({})).tray ?? true                    // app icons (Steam, Discord) in the bar
    // Desktop pages: Home and Projects each live on one workspace, like the Agents deck
    readonly property var projects: all.projects ?? ({})
    readonly property string terminal: all.apps?.terminal ?? "kitty"
    readonly property string fileManager: all.apps?.files ?? "nautilus"
    readonly property var notifications: all.notifications ?? ({})
    readonly property bool notifDnd: notifications.dnd ?? false        // do not disturb
    readonly property int notifTimeout: notifications.timeout ?? 6     // seconds a pop-up stays
    // Quiet hours: do not disturb switches on by itself between two times
    readonly property bool quietPlan: notifications.plan ?? false
    readonly property string quietFrom: notifications.from ?? "22:00"
    readonly property string quietTo: notifications.to ?? "07:00"
    readonly property string quietDays: notifications.days ?? "daily"   // daily | weekdays | weekends (the night it starts)
    readonly property string quietState: notifications.planState ?? "out"   // out | in | held (held: the plan switched it on)
    readonly property bool barFocus: (all.bar ?? ({})).focus ?? true    // a tomato and the time left while the focus timer runs
    readonly property bool barDnd: (all.bar ?? ({})).dnd ?? true        // a bell with a line through it while quiet
    readonly property string osdBacklight: (all.osd ?? ({})).backlight ?? ""   // "" = first one in /sys/class/backlight
    readonly property string mode: all.mode ?? "normal"   // normal | focus | zen | meeting | cinema | game (see Modes)
    readonly property var modes: all.modes ?? ({})         // until, minutes: a mode that ends by itself

    readonly property int wallpaperShuffleMinutes: (all.wallpaper ?? ({})).shuffle_minutes ?? 0   // 0 = never change by itself

    function set(key, value) { Quickshell.execDetached([riceId, "set", key, String(value)]) }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.all = JSON.parse(file.text()) } catch (e) { retry.restart() }
        }
    }
    Timer { id: retry; interval: 120; onTriggered: file.reload() }
}
