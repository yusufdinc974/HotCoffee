import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.services

// Game mode by itself: when a game's window opens the desktop switches to
// game mode, and when the last one closes it goes back to normal. Only a mode
// this watch (or the games shelf) switched on is switched off again; a mode you
// picked yourself stays until you change it.
//
// A window is a game when Hyprland says so (content type "game"), when it is
// a Steam game (steam_app_123) or gamescope, or when its class is in
// Settings > Games. A game started from the shelf also counts the first new
// window that is not a launcher, for games with a class nobody knows.
Scope {
    id: watch

    property bool auto: false        // game mode came from here, so it may end here
    property var open: []            // every window now, by address
    property var games: []           // the game windows now
    property var adopted: []         // new windows after a launch from the shelf
    property var before: []          // what was open when that launch began
    property bool waiting: false     // a launched game's window has not shown yet

    readonly property var known: [/^steam_app_\d+$/i, /^gamescope$/i]
    // launchers and the shell itself are never the game
    readonly property var notGames: /^(steam|steamwebhelper|heroic|com\.heroicgameslauncher\.hgl|lutris|net\.lutris\.lutris|org\.prismlauncher\.prismlauncher|bottles|com\.usebottles\.bottles|org\.quickshell|quickshell)$/i

    function glob(word) {
        return new RegExp("^" + word.replace(/[.+?^${}()|[\]\\]/g, "\\$&").replace(/\*/g, ".*") + "$", "i")
    }
    function isGame(c) {
        if (c.contentType === "game") return true
        const cls = c.class || c.initialClass || ""
        return cls !== "" && known.concat(Settings.gamesClasses.map(glob)).some(r => r.test(cls))
    }

    function check() { if (!clients.running) clients.running = true; else again.restart() }

    Process {
        id: clients
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = []
                try { list = JSON.parse(text).filter(c => c.mapped) } catch (e) { return }
                watch.open = list.map(c => c.address)
                if (watch.waiting) {
                    const fresh = list.filter(c => !watch.before.includes(c.address) && !watch.notGames.test(c.class || ""))
                    if (fresh.length > 0) {
                        watch.adopted = fresh.map(c => c.address)
                        watch.waiting = false
                        launchWait.stop()
                    }
                }
                watch.adopted = watch.adopted.filter(a => watch.open.includes(a))
                const found = list.filter(c => watch.isGame(c)).map(c => c.address)
                const had = watch.games.length > 0
                watch.games = found.concat(watch.adopted.filter(a => !found.includes(a)))
                watch.changed(had, watch.games.length > 0)
            }
        }
    }

    // only on the step from none to some, and back: leaving game mode by hand mid-game sticks
    function changed(had, has) {
        if (has) {
            leave.stop()
            if (!had && Settings.gamesAuto && Modes.mode === "normal") { auto = true; Modes.set("game") }
        } else if (had && auto && !waiting) {
            leave.restart()            // a moment, for games that swap a launcher window for the real one
        }
    }

    Timer { id: debounce; interval: 300; onTriggered: watch.check() }
    Timer { id: again; interval: 400; onTriggered: watch.check() }
    Timer { id: late; interval: 2500; onTriggered: watch.check() }   // some set their content type after they show
    Timer {
        id: leave; interval: 4000
        onTriggered: {
            if (watch.games.length > 0 || watch.waiting) return
            if (watch.auto && Modes.mode === "game") Modes.set("normal")
            watch.auto = false
        }
    }
    Timer {                            // a launched game that never showed a window
        id: launchWait; interval: 180000
        onTriggered: { watch.waiting = false; if (watch.games.length === 0 && watch.auto) leave.restart() }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "openwindow") { debounce.restart(); late.restart() }
            else if (event.name === "closewindow" || event.name === "windowtitlev2") debounce.restart()
        }
    }
    Component.onCompleted: check()

    IpcHandler {
        target: "gamewatch"
        // the games shelf started a game (and already switched to game mode)
        function launched(name: string): void {
            if (Settings.gamesGameMode) watch.auto = true
            watch.before = watch.open.slice()
            watch.adopted = []
            watch.waiting = true
            launchWait.restart()
            watch.check()
        }
        function status(): string {
            return JSON.stringify({ games: watch.games, auto: watch.auto, waiting: watch.waiting, mode: Modes.mode })
        }
    }
}
