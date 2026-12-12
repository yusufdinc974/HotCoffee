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
    // Bar layout: which edge it sits on and what it looks like there
    readonly property string barPosition: ["top", "bottom", "left", "right"].includes(bar.position) ? bar.position : "top"
    // Media (what is playing) and Games (your library) are windows
    readonly property var media: all.media ?? ({})
    readonly property bool mediaArtColours: media.artColours ?? true   // tint the window with the album cover
    readonly property var games: all.games ?? ({})
    readonly property bool gamesGameMode: games.gameMode ?? true    // switch to game mode before a game starts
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
    readonly property bool lockOnSuspend: (all.power ?? ({})).lockOnSuspend ?? false    // lock before Suspend
    readonly property var kbLayouts: String((all.keyboard ?? ({})).layout ?? "us").split(",").map(l => l.trim()).filter(l => l !== "")
    readonly property string weatherCity: String((all.weather ?? ({})).city ?? "").trim()       // "" keeps weather off
    readonly property bool barSystem: (all.bar ?? ({})).system ?? false                 // CPU, memory, temperature in the bar
    readonly property int batteryLow: (all.power ?? ({})).batteryLow ?? 15              // percent: a notice
    readonly property int batteryCritical: (all.power ?? ({})).batteryCritical ?? 7     // percent: an urgent one
    readonly property bool trayShown: (all.bar ?? ({})).tray ?? true                    // app icons (Steam, Discord) in the bar
    // Desktop pages: Home and Projects each live on one workspace, like the Agents deck
    readonly property var projects: all.projects ?? ({})
    readonly property string terminal: all.apps?.terminal ?? "kitty"
    readonly property string fileManager: all.apps?.files ?? "nautilus"
    readonly property var notifications: all.notifications ?? ({})
    readonly property bool notifDnd: notifications.dnd ?? false        // do not disturb
    readonly property int notifTimeout: notifications.timeout ?? 6     // seconds a pop-up stays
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
