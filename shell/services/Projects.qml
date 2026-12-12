pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// The git repositories you work in, newest first. `hotcoffee projects` does
// the looking (read-only); this asks it only while a page that shows projects
// is on screen, and then at most once a minute.
Singleton {
    id: root

    property var list: []           // [{name, path, short, branch, dirty, subject, commit_time, activity}]
    property bool loaded: false
    property int viewers: 0         // pages on screen right now
    property real asked: 0
    property real now: Date.now() / 1000

    function refresh() {
        asked = Date.now()
        now = asked / 1000
        scan.running = true
    }
    // Flicking between workspaces should not start a scan every time
    onViewersChanged: if (viewers > 0 && (!loaded || Date.now() - asked > 10000)) refresh()
    Timer { interval: 60000; running: root.viewers > 0; repeat: true; onTriggered: root.refresh() }

    Process {
        id: scan
        command: [Theme.riceId, "projects"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.list = JSON.parse(text) } catch (e) { return }
                root.loaded = true
                root.now = Date.now() / 1000
            }
        }
    }

    // "12 min ago", in plain words
    function ago(t) {
        if (!t) return ""
        const s = Math.max(0, now - t)
        if (s < 90) return "just now"
        if (s < 3600) return Math.round(s / 60) + " min ago"
        if (s < 86400) { const h = Math.round(s / 3600); return h + (h === 1 ? " hour ago" : " hours ago") }
        if (s < 86400 * 2) return "yesterday"
        if (s < 86400 * 14) return Math.round(s / 86400) + " days ago"
        if (s < 86400 * 60) return Math.round(s / 86400 / 7) + " weeks ago"
        if (s < 86400 * 365) return Math.round(s / 86400 / 30) + " months ago"
        return "over a year ago"
    }
    function changes(p) {
        if (p.dirty === null || p.dirty === undefined) return "could not check"
        if (p.dirty === 0) return "clean"
        return p.dirty + (p.dirty === 1 ? " file changed" : " files changed")
    }
    // A steady colour for each project, from its name
    function tint(name) {
        let h = 7
        for (let i = 0; i < name.length; i++) h = (h * 31 + name.charCodeAt(i)) % 360
        return Qt.hsla(h / 360, 0.7, Theme.dark ? 0.68 : 0.56, 1)
    }
    // Agents at work in this project right now
    function agentsIn(p) {
        return Agents.sessions.filter(s => (s.root || s.cwd) === p.path || (s.cwd ?? "").startsWith(p.path + "/"))
    }

    // The terminal starts in the project's folder, whichever terminal it is
    function openTerminal(p) {
        Quickshell.execDetached({ command: Settings.terminal.split(" ").filter(w => w !== ""), workingDirectory: p.path })
    }
    function openFiles(p) {
        Quickshell.execDetached(Settings.fileManager.split(" ").filter(w => w !== "").concat([p.path]))
    }

    IpcHandler {
        target: "projectlist"
        function refresh(): void { root.refresh() }
        function count(): int { return root.list.length }
        function terminal(index: int): void { if (root.list[index]) root.openTerminal(root.list[index]) }
        function files(index: int): void { if (root.list[index]) root.openFiles(root.list[index]) }
    }
}
