pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Every agent session on this machine, as reported by the hub.
// Nothing here knows about a specific agent: sessions carry an agent id,
// a state (working, needs, done, idle) and a timeline.
Singleton {
    id: root

    property var sessions: []
    readonly property int count: sessions.length
    readonly property var needing: sessions.filter(s => s.state === "needs")
    readonly property var working: sessions.filter(s => s.state === "working")
    readonly property var finished: sessions.filter(s => s.state === "done")
    readonly property var attention: needing.length > 0 ? needing[0] : null

    // A clock that only ticks while there is something to time
    property real now: Date.now() / 1000
    Timer { interval: 1000; running: root.count > 0; repeat: true; onTriggered: root.now = Date.now() / 1000 }

    readonly property var labels: ({ "claude-code": "Claude", "codex": "Codex", "aider": "Aider", "gemini": "Gemini", "opencode": "OpenCode" })
    function label(agent) {
        return labels[agent] ?? (agent.charAt(0).toUpperCase() + agent.slice(1))
    }
    function colorOf(state) {
        return state === "needs" ? Theme.needs : state === "working" ? Theme.working : state === "done" ? Theme.done : Theme.muted
    }
    function stateText(state) {
        return state === "needs" ? "needs you" : state === "working" ? "working" : state === "done" ? "done" : "idle"
    }
    function elapsed(since) {
        const s = Math.max(0, Math.floor(now - since))
        if (s < 60) return s + "s"
        if (s < 3600) return Math.floor(s / 60) + "m"
        return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m"
    }
    function clock(t) { return Qt.formatDateTime(new Date(t * 1000), "HH:mm:ss") }

    function focusWindow(key) { Quickshell.execDetached([Theme.riceId, "agent", "focus", key]) }

    readonly property var order: ({ needs: 0, working: 1, done: 2, idle: 3 })
    function load(text) {
        let list = []
        try { list = JSON.parse(text).sessions ?? [] } catch (e) { retry.restart(); return }
        list.sort((a, b) => (order[a.state] - order[b.state]) || (b.updated - a.updated))
        sessions = list
    }

    FileView {
        id: file
        path: Theme.stateDir + "/agents.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: root.load(file.text())
        onLoadFailed: root.sessions = []
    }
    Timer { id: retry; interval: 120; onTriggered: file.reload() }

    // Forget sessions whose process is gone (a crash, a closed terminal)
    Timer {
        interval: 20000; running: root.count > 0; repeat: true
        onTriggered: Quickshell.execDetached([Theme.riceId, "agent", "prune"])
    }
}
