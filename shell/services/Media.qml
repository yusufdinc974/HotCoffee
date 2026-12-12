pragma Singleton
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQuick

// What is playing, for the Media page: the player you picked (or the one that
// is playing), what comes next if the player tells, the music and video apps
// that are installed, and sound levels for the visualiser when `cava` exists.
Singleton {
    id: root

    property int viewers: 0                         // Media pages on screen right now
    readonly property var players: Mpris.players.values
    property string chosen: ""                      // bus name of the player you clicked
    readonly property var player: players.find(p => p.dbusName === chosen)
                                  ?? players.find(p => p.isPlaying) ?? players[0] ?? null
    readonly property bool hasTrack: player !== null && (player.trackTitle ?? "") !== ""
    readonly property bool playing: player?.isPlaying ?? false

    // Colour taken from the album art by the page; the theme's accent until then
    property real artHue: 0
    property real artSat: 0.7
    property bool artTinted: false
    readonly property color artTint: Qt.hsla(artHue, artSat, Theme.dark ? 0.7 : 0.45, 1)   // readable on the theme
    property color tint: artTinted && Settings.mediaArtColours ? artTint : Theme.accent
    Behavior on tint { ColorAnimation { duration: 260 } }

    // The page hands over a tiny copy of the cover (RGBA bytes); the strongest
    // colour family in it wins. A grey cover keeps the theme's accent.
    function readArt(pixels) {
        const buckets = []
        for (let b = 0; b < 12; b++) buckets.push({ weight: 0, x: 0, y: 0, sat: 0 })
        let total = 0
        for (let i = 0; i + 3 < pixels.length; i += 4) {
            const r = pixels[i] / 255, g = pixels[i + 1] / 255, b = pixels[i + 2] / 255
            const max = Math.max(r, g, b), min = Math.min(r, g, b), chroma = max - min
            total++
            if (chroma < 0.12) continue
            const hue = (max === r ? ((g - b) / chroma + 6) % 6 : max === g ? (b - r) / chroma + 2 : (r - g) / chroma + 4) / 6
            const light = (max + min) / 2
            const bucket = buckets[Math.floor(hue * 12) % 12]
            bucket.weight += chroma
            bucket.x += Math.cos(hue * 2 * Math.PI) * chroma
            bucket.y += Math.sin(hue * 2 * Math.PI) * chroma
            bucket.sat += chroma * chroma / Math.max(0.05, 1 - Math.abs(2 * light - 1))
        }
        const best = buckets.reduce((a, b) => b.weight > a.weight ? b : a)
        if (total === 0 || best.weight / total < 0.03) { artTinted = false; return }
        artHue = (Math.atan2(best.y, best.x) / (2 * Math.PI) + 1) % 1
        artSat = Math.max(0.6, Math.min(0.9, best.sat / best.weight))
        artTinted = true
    }

    function name(p) { return p?.identity || (p?.dbusName ?? "").replace("org.mpris.MediaPlayer2.", "") || "Player" }
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        const m = Math.floor(s / 60), h = Math.floor(m / 60)
        const two = n => (n < 10 ? "0" : "") + n
        return h > 0 ? h + ":" + two(m % 60) + ":" + two(s % 60) : m + ":" + two(s % 60)
    }

    // Players do not announce every second; ask for the position while the page shows it
    Timer {
        interval: 1000; repeat: true
        running: root.viewers > 0 && root.playing
        onTriggered: root.player?.positionChanged()
    }

    // ---------- up next: only a few players expose a track list ----------
    property var queue: []
    readonly property string queueKey: (player?.dbusName ?? "") + "|" + (player?.trackTitle ?? "")
    function askQueue() {
        if (viewers > 0 && player) { ask.command = [Theme.riceId, "media", "queue", player.dbusName]; ask.running = true }
        else queue = []
    }
    onQueueKeyChanged: askQueue()
    onViewersChanged: if (viewers > 0) askQueue()
    Process {
        id: ask
        stdout: StdioCollector {
            onStreamFinished: { try { root.queue = JSON.parse(text) } catch (e) { root.queue = [] } }
        }
    }

    // ---------- music and video apps that are installed ----------
    readonly property var apps: {
        const known = [
            { ids: ["spotify", "com.spotify.Client", "spotify-launcher"], name: "Spotify", glyph: "" },
            { ids: ["org.gnome.Music"], name: "Music", glyph: "" },
            { ids: ["org.gnome.Decibels"], name: "Decibels", glyph: "" },
            { ids: ["mpv", "io.mpv.Mpv"], name: "mpv", glyph: "" },
            { ids: ["vlc", "org.videolan.VLC"], name: "VLC", glyph: "" },
            { ids: ["org.gnome.Showtime"], name: "Video Player", glyph: "" },
        ]
        const have = {}
        for (const entry of DesktopEntries.applications.values) have[entry.id] = true
        const found = []
        for (const app of known) {
            const id = app.ids.find(i => have[i])
            if (id) found.push({ id: id, name: app.name, glyph: app.glyph })
        }
        // YouTube Music lives in the browser
        const browser = Settings.all.apps?.browser ?? "firefox"
        if (Object.keys(have).some(id => id.toLowerCase().includes(browser.toLowerCase())))
            found.push({ id: "youtube-music", name: "YouTube Music", glyph: "" })
        return found
    }
    function launch(app) {
        if (app) Quickshell.execDetached([Theme.riceId, "media", "launch", app.id])
    }

    // ---------- sound levels from cava, if it is installed ----------
    readonly property int bars: 36
    property bool hasCava: false
    property var levels: []                         // 0..1 for each bar; empty without cava
    Process {
        running: true
        command: ["sh", "-c", "command -v cava"]
        onExited: code => root.hasCava = code === 0
    }
    Process {
        id: cava
        running: root.hasCava && root.viewers > 0 && root.playing
        // cava wants its settings in a file; stdin gives it one without writing to disk
        command: ["sh", "-c", "printf '[general]\\nbars = " + root.bars + "\\nframerate = 30\\n[output]\\nmethod = raw\\n"
                              + "raw_target = /dev/stdout\\ndata_format = ascii\\nascii_max_range = 100\\n' | exec cava -p /dev/stdin"]
        stdout: SplitParser {
            onRead: line => {
                const values = line.split(";").filter(v => v !== "").map(v => Math.min(1, Number(v) / 100))
                if (values.length > 0 && values.every(v => !isNaN(v))) root.levels = values
            }
        }
        onRunningChanged: if (!running) root.levels = []
    }

    IpcHandler {
        target: "player"
        function refresh(): void { root.askQueue() }
        function count(): int { return root.players.length }
        function apps(): string { return root.apps.map(a => a.id).join(" ") }
        function launch(index: int): string {
            const app = root.apps[index]
            if (!app) return "no app at " + index
            root.launch(app)
            return app.id
        }
        function choose(index: int): void { if (root.players[index]) root.chosen = root.players[index].dbusName }
        function toggle(): void { root.player?.togglePlaying() }
        function next(): void { root.player?.next() }
        function previous(): void { root.player?.previous() }
        function title(): string { return root.player?.trackTitle ?? "" }
        function colour(): string { return root.artTinted ? String(root.artTint) : "theme" }
        function queued(): int { return root.queue.length }
        function cava(): string { return root.hasCava ? "cava, " + root.levels.length + " bars" : "no cava" }
    }
}
