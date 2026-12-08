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
    // "Claude", or "Claude thread" for a project thread running on this machine
    function nameOf(s) { return label(s.agent) + (s.origin === "thread" ? " thread" : "") }
    function groupOf(s) { return s.root || s.cwd }
    // Where a session sits among neighbours of the same project: "", "first", "middle", "last"
    function linkOf(index) {
        const g = groupOf(sessions[index])
        const before = index > 0 && groupOf(sessions[index - 1]) === g
        const after = index < sessions.length - 1 && groupOf(sessions[index + 1]) === g
        return before && after ? "middle" : before ? "last" : after ? "first" : ""
    }
    // Who is who: every agent has its own colour, and its threads or helpers
    // on the same project wear lighter and darker tones of it.
    readonly property var hues: [262, 32, 190, 335, 95, 222, 8, 160]
    function identity(s) {
        const h = hues[(s.hue ?? 0) % hues.length] / 360
        const step = [0, 0.13, -0.13, 0.22, -0.2][(s.tone ?? 0) % 5]
        const l = (Theme.dark ? 0.68 : 0.58) + step
        return Qt.hsla(h, step > 0 ? 0.62 : 0.74, l, 1)
    }
    function groupSize(s) { const g = groupOf(s); return sessions.filter(o => groupOf(o) === g).length }
    // A thread sitting next to the main agent it belongs to is drawn smaller
    function isMinor(s) {
        return s.origin === "thread"
            && sessions.some(o => o.key !== s.key && o.agent === s.agent && groupOf(o) === groupOf(s) && o.origin !== "thread")
    }
    // Helpers the agent started inside its session, newest last
    function helpersOf(s) { return s.helpers ?? [] }
    function helperColor(s, i) {
        const base = identity(s)
        return i % 2 === 0 ? Qt.lighter(base, 1.22) : Qt.darker(base, 1.18)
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

    // ---------- turning raw events into a few big, plain-word steps ----------

    readonly property var icons: ({
        ask: "\uf075", look: "\uf02d", edit: "\uf040", run: "\uf120", test: "\uf0c3",
        helper: "\uf0c0", other: "\uf013", needs: "\uf128", done: "\uf00c", more: "\uf141", idle: "\uf186"
    })

    function category(tool, detail) {
        const t = (tool || "").toLowerCase()
        if (t === "compact") return "skip"
        if (/^(read|grep|glob|ls|view|list)/.test(t) || t.includes("search") || t.includes("fetch")) return "look"
        if (/^(edit|write|multiedit|notebookedit|apply_patch|patch|create)/.test(t)) return "edit"
        if (/^(bash|shell|exec|local_shell|terminal)/.test(t))
            return /(^|[\s\/])(test|tests|pytest|jest|vitest|ctest)(\s|$)/.test(detail || "") ? "test" : "run"
        if (/^(task|agent)/.test(t)) return "helper"
        return "other"
    }
    function base(path) { return (path || "").split("/").pop() }

    // Steps since the last request: [{cat, icon, title, sub, count, current}]
    function steps(session) {
        const events = session?.events ?? []
        let start = 0
        for (let i = events.length - 1; i >= 0; i--) if (events[i].kind === "prompt") { start = i; break }
        const groups = []
        for (let i = start; i < events.length; i++) {
            const e = events[i]
            let cat = null
            if (e.kind === "prompt") cat = "ask"
            else if (e.kind === "tool") cat = category(e.tool, e.detail)
            else if (e.kind === "needs") cat = "needs"
            else if (e.kind === "done") cat = "done"
            if (!cat || cat === "skip") continue
            const last = groups[groups.length - 1]
            if (last && last.cat === cat && cat !== "ask" && cat !== "needs" && cat !== "done") {
                last.count++
                last.items.push(e.detail)
            } else {
                groups.push({ cat: cat, count: 1, items: [e.detail], tool: e.tool })
            }
        }
        const working = session.state === "working"
        return groups.map((g, i) => {
            const current = i === groups.length - 1
            const now = current && working
            const names = [...new Set(g.items.map(base).filter(n => n !== ""))]
            let title = "", sub = ""
            switch (g.cat) {
            case "ask":    title = now ? "Thinking" : "Asked"; sub = g.items[0]; break
            case "look":   title = now ? "Looking around" : "Looked around"
                           sub = g.count === 1 ? names[0] ?? "" : g.count + " files and searches"; break
            case "edit":   title = (now ? "Editing " : "Edited ") + (names.length === 1 ? names[0] : names.length + " files")
                           sub = names.length > 1 ? names.slice(0, 4).join(", ") : ""; break
            case "run":    title = now ? "Running a command" : (g.count === 1 ? "Ran a command" : "Ran " + g.count + " commands")
                           sub = g.items[g.items.length - 1]; break
            case "test":   title = now ? "Running tests" : "Ran the tests"; sub = g.items[g.items.length - 1]; break
            case "helper": title = now ? "Working with a helper" : "Asked a helper"; sub = g.items[0]; break
            case "needs":  title = "Needs your OK"; sub = (g.tool ? g.tool + ":  " : "") + g.items[0]; break
            case "done":   title = "Done"; sub = g.items[0]; break
            default:       title = (now ? "Using " : "Used ") + (g.tool || "a tool"); sub = g.items[0]
            }
            return { cat: g.cat, icon: icons[g.cat], title: title, sub: sub, count: g.count, current: current }
        })
    }

    // One line for "what is it doing right now"
    function nowOf(session) {
        const list = steps(session)
        const last = list[list.length - 1]
        if (session.state === "needs")
            return { icon: icons.needs, title: "Can I do this?", sub: (session.tool ? session.tool + ":  " : "") + session.detail }
        if (session.state === "done")
            return { icon: icons.done, title: "Finished", sub: session.detail }
        if (session.state === "idle" || !last)
            return { icon: icons.idle, title: "Waiting for a request", sub: "" }
        return { icon: last.icon, title: last.title, sub: last.sub }
    }

    function focusWindow(key) { Quickshell.execDetached([Theme.riceId, "agent", "focus", key]) }

    readonly property var order: ({ needs: 0, working: 1, done: 2, idle: 3 })
    function load(text) {
        let list = []
        try { list = JSON.parse(text).sessions ?? [] } catch (e) { retry.restart(); return }
        // Agents of one project sit together; the project that needs you most comes first
        const rank = {}
        for (const s of list) {
            const g = s.root || s.cwd
            rank[g] = Math.min(rank[g] ?? 9, order[s.state] ?? 9)
        }
        list.sort((a, b) => {
            const ga = a.root || a.cwd, gb = b.root || b.cwd
            if (ga !== gb) return (rank[ga] - rank[gb]) || (ga < gb ? -1 : 1)
            return (order[a.state] - order[b.state]) || (a.started - b.started)
        })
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
