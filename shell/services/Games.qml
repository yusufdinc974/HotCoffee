pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Your games across launchers, newest played first. `hotcoffee games --json`
// does the looking (read-only); this asks only while the Games page is on
// screen, and starts a game through its own launcher.
Singleton {
    id: root

    property var list: []           // [{id, source, launcher, name, cover, icon, last_played, command}]
    property bool loaded: false
    property int viewers: 0         // Games pages on screen right now
    property real asked: 0
    property real now: Date.now() / 1000
    property string filter: "all"   // all | steam | heroic | lutris | prism | desktop
    property string query: ""

    // The launchers that have games here, in a steady order, for the filter chips
    readonly property var sources: {
        const names = { steam: "Steam", heroic: "Heroic", lutris: "Lutris", prism: "Prism", desktop: "Apps" }
        return Object.keys(names).filter(s => list.some(g => g.source === s))
                     .map(s => ({ id: s, name: names[s], count: list.filter(g => g.source === s).length }))
    }
    readonly property var shown: {
        const q = query.trim().toLowerCase()
        return list.filter(g => (filter === "all" || g.source === filter) && (q === "" || g.name.toLowerCase().includes(q)))
    }
    // A chip for a launcher that has gone must not leave the page empty
    onSourcesChanged: if (filter !== "all" && !sources.some(s => s.id === filter)) filter = "all"

    function refresh() {
        asked = Date.now()
        now = asked / 1000
        scan.running = true
    }
    // Flicking between workspaces should not start a scan every time
    onViewersChanged: if (viewers > 0 && (!loaded || Date.now() - asked > 10000)) refresh()

    Process {
        id: scan
        command: [Theme.riceId, "games", "--json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.list = JSON.parse(text) } catch (e) { return }
                root.loaded = true
                root.now = Date.now() / 1000
            }
        }
    }

    // The command line tool starts it (and switches to game mode first, if that exists)
    property string starting: ""    // id of the game that was just started; its cover says so for a moment
    Timer { id: settle; interval: 2600; onTriggered: root.starting = "" }
    function launch(game) {
        if (!game) return
        starting = game.id
        settle.restart()
        Quickshell.execDetached([Theme.riceId, "games", "launch", game.id])
    }

    function played(game) {
        if (!game.last_played) return "not played yet"
        const s = Math.max(0, now - game.last_played)
        if (s < 3600) return "played just now"
        if (s < 86400) return "played today"
        if (s < 86400 * 2) return "played yesterday"
        if (s < 86400 * 14) return "played " + Math.round(s / 86400) + " days ago"
        if (s < 86400 * 60) return "played " + Math.round(s / 86400 / 7) + " weeks ago"
        if (s < 86400 * 365) return "played " + Math.round(s / 86400 / 30) + " months ago"
        return "played over a year ago"
    }
    // A steady colour for each game, from its name (for covers we have to draw ourselves)
    function tint(name) {
        let h = 11
        for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 100003
        return Qt.hsla((h % 360) / 360, 0.68, Theme.dark ? 0.6 : 0.54, 1)
    }
    // A cover is a file or, for Heroic art that was never downloaded, a web address
    function coverUrl(game) {
        const c = game.cover ?? ""
        return c === "" ? "" : c.startsWith("http") ? c : "file://" + c
    }

    IpcHandler {
        target: "gamelib"
        function refresh(): void { root.refresh() }
        function count(): int { return root.list.length }
        function shown(): int { return root.shown.length }
        function launch(index: int): string {
            const game = root.shown[index]
            if (!game) return "no game at " + index
            root.launch(game)
            return game.id
        }
        function setFilter(source: string): void { root.filter = source }
        function setQuery(text: string): void { root.query = text }
    }
}
