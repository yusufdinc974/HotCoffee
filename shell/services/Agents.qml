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
    readonly property var troubled: sessions.filter(s => s.state === "error" || s.state === "lost")
    readonly property var attention: needing.length > 0 ? needing[0] : null

    // A clock that only ticks while there is something to time
    property real now: Date.now() / 1000
    Timer { interval: 1000; running: root.count > 0; repeat: true; onTriggered: root.now = Date.now() / 1000 }

    readonly property var labels: ({ "claude-code": "Claude", "codex": "Codex", "aider": "Aider", "gemini": "Gemini", "opencode": "OpenCode" })
    function label(agent) {
        return labels[agent] ?? (agent.charAt(0).toUpperCase() + agent.slice(1))
    }
    // "Claude", or "Claude thread" for a project thread running on this machine
    function plainName(s) {
        if (s.virtual) return label(s.agent) + " project"
        if (s.helper) return s.typeName + " helper"
        return s.origin === "thread" ? "Thread" : label(s.agent)
    }
    // The name on a name plate; it says "full" when the session's context is almost used up
    function nameOf(s) { return plainName(s) + (nearlyFull(s) ? " · " + fullWord : "") }
    function titleOf(s) {
        if (s.helper) return plainName(s)
        if (s.origin === "thread") return "Thread"
        return plainName(s) + " · " + (s.project || "no project") + (s.host ? " @ " + s.host : "")
    }
    function groupOf(s) { return s.root || s.cwd }
    // Who is who: every agent has its own colour; its little ones wear tones of it.
    readonly property var hues: [262, 32, 190, 335, 95, 222, 8, 160]
    function identity(s) {
        if (s.tint) return s.tint
        const h = hues[(s.hue ?? 0) % hues.length] / 360
        const step = [0, 0.13, -0.13, 0.22, -0.2][(s.tone ?? 0) % 5]
        const l = (Theme.dark ? 0.68 : 0.58) + step
        return Qt.hsla(h, step > 0 ? 0.62 : 0.74, l, 1)
    }

    // ---------- who belongs to whom ----------
    // A main agent can have little ones: the threads of a Claude project
    // (their main is the project itself, whose coordinator runs in the cloud)
    // and the helpers an agent starts inside its session.

    function childColor(base, i) {
        return [Qt.lighter(base, 1.22), Qt.darker(base, 1.2), Qt.lighter(base, 1.4), Qt.darker(base, 1.45)][i % 4]
    }
    function helperAsSession(p, h) {
        return { key: p.key + "#" + h.id, helper: true, parentKey: p.key, agent: p.agent, typeName: h.type, task: h.task,
                 state: h.state, detail: h.detail, tool: h.tool, since: h.state === "done" ? h.updated : h.started,
                 steps: h.steps, events: [], helpers: [], window: p.window, project: p.project, origin: "helper" }
    }
    readonly property var tree: {
        const tops = [], projects = {}
        for (const s of sessions) {
            if (s.origin === "thread") {
                const id = s.parent || ("root:" + groupOf(s))
                let node = projects[id]
                if (!node) {
                    node = projects[id] = { s: null, kids: [], threads: [], id: id, name: "" }
                    tops.push(node)
                }
                node.threads.push(s)
                if (s.parent_name) node.name = s.parent_name
            } else {
                tops.push({ s: s, kids: (s.helpers ?? []).map(h => helperAsSession(s, h)) })
            }
        }
        for (const node of tops) {
            if (node.s) {
                const base = identity(node.s)
                node.kids = node.kids.map((k, i) => Object.assign(k, { tint: childColor(base, i) }))
                continue
            }
            // The project figure: it stands for the coordinator and sums up its threads
            const t = node.threads
            const worst = t.slice().sort((a, b) => order[a.state] - order[b.state])[0]
            const n = st => t.filter(x => x.state === st).length
            const parts = []
            if (n("needs")) parts.push(n("needs") + (n("needs") === 1 ? " needs you" : " need you"))
            if (n("working")) parts.push(n("working") + " working")
            if (n("done")) parts.push(n("done") + " done")
            if (n("idle")) parts.push(n("idle") + " idle")
            node.s = { key: "project:" + node.id, virtual: true, agent: t[0].agent, origin: "project",
                       state: worst.state, since: worst.since, project: node.name || t[0].project, root: t[0].root, cwd: t[0].cwd,
                       hue: t[0].hue, tone: 0, events: [], helpers: [], window: "", detail: "", tool: "",
                       summary: parts.join("  ·  "), threads: t.length }
            const base = identity(node.s)
            node.kids = t.map((k, i) => Object.assign({}, k, { tint: childColor(base, i), parentKey: node.s.key }))
        }
        return tops
    }

    // Folded: the little ones are tiny and stick to their main. Open: they get their own, smaller, places.
    property var opened: ({})
    function isOpen(key) { return opened[key] ?? (Settings.agentsChildren === "open") }
    function toggle(key) { const o = Object.assign({}, opened); o[key] = !isOpen(key); opened = o }

    // Everyone who gets a place, in order: [{s, main, node, gap, link, index}]
    readonly property var seats: {
        const out = []
        let before = null
        for (const node of tree) {
            const open = node.kids.length > 0 && isOpen(node.s.key)
            const g = groupOf(node.s)
            out.push({ s: node.s, main: true, node: node, open: open, gap: before !== null && before !== g, link: open ? "first" : "" })
            if (open)
                node.kids.forEach((k, i) => out.push({ s: k, main: false, node: node, open: true, gap: false,
                                                       link: i === node.kids.length - 1 ? "last" : "middle" }))
            before = g
        }
        return out
    }
    function kidsWord(node) {
        const threads = node.kids.filter(k => !k.helper).length, helpers = node.kids.length - threads
        const parts = []
        if (threads) parts.push(threads + (threads === 1 ? " thread" : " threads"))
        if (helpers) parts.push(helpers + (helpers === 1 ? " helper" : " helpers"))
        return parts.join(", ")
    }

    function colorOf(state) {
        return state === "needs" || state === "error" || state === "lost" ? Theme.needs
             : state === "working" ? Theme.working : state === "done" ? Theme.done : Theme.muted
    }
    function stateText(state) {
        return state === "needs" ? "needs you" : state === "working" ? "working" : state === "done" ? "done"
             : state === "error" ? "stopped with an error" : state === "lost" ? "stopped unexpectedly" : "idle"
    }
    // Working, but nothing has been heard from it for a long while
    function quiet(s) {
        return s.state === "working" && !s.helper && !s.virtual && s.updated && now - s.updated > Settings.agentsQuietMinutes * 60
    }
    function statusLine(s) {
        const full = nearlyFull(s) ? " · " + fullWord : ""
        if (quiet(s)) return "quiet for " + elapsed(s.updated) + full
        return stateText(s.state) + " · " + elapsed(s.since) + full
    }
    // Your click on Allow or Deny, for an agent whose question is waiting on the desktop
    function canAnswer(s) { return s.state === "needs" && !!s.request }
    function answer(key, behavior) { Quickshell.execDetached([Theme.riceId, "agent", "answer", key, behavior]) }

    function elapsed(since) {
        const s = Math.max(0, Math.floor(now - since))
        if (s < 60) return s + "s"
        if (s < 3600) return Math.floor(s / 60) + "m"
        return Math.floor(s / 3600) + "h " + Math.floor((s % 3600) / 60) + "m"
    }
    function clock(t) { return Qt.formatDateTime(new Date(t * 1000), "HH:mm:ss") }

    // ---------- turning raw events into a few big, plain-word steps ----------

    readonly property var icons: ({
        error: "\uf071", quiet: "\uf252", ask: "\uf075", look: "\uf02d", edit: "\uf040", run: "\uf120", test: "\uf0c3",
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
        if (session.virtual)
            return { icon: icons.helper, title: session.threads + (session.threads === 1 ? " thread" : " threads"), sub: session.summary }
        if (session.helper) {
            if (session.state === "done") return { icon: icons.done, title: "Finished", sub: session.detail || session.task }
            return { icon: session.tool ? icons[category(session.tool, session.detail)] : icons.helper,
                     title: session.task || "Helping", sub: session.tool ? session.tool + "  " + session.detail : "starting" }
        }
        const list = steps(session)
        const last = list[list.length - 1]
        if (session.state === "error")
            return { icon: icons.error, title: session.detail || "Stopped with an error", sub: "It will carry on when you ask it again." }
        if (session.state === "lost")
            return { icon: icons.error, title: "Stopped unexpectedly", sub: "Its terminal was closed, or it crashed." }
        if (quiet(session))
            return { icon: icons.quiet, title: "Quiet for " + elapsed(session.updated), sub: "Last seen: " + (session.tool ? session.tool + "  " : "") + session.detail }
        if (session.state === "needs")
            return { icon: icons.needs, title: "Can I do this?", sub: (session.tool ? session.tool + ":  " : "") + session.detail }
        if (session.state === "done")
            return { icon: icons.done, title: "Finished", sub: session.detail }
        if (session.state === "idle" || !last)
            return { icon: icons.idle, title: "Waiting for a request", sub: "" }
        return { icon: last.icon, title: last.title, sub: last.sub }
    }

    // A chime when someone newly needs you or fails (never for every event)
    readonly property string alarmKey: sessions.filter(s => order[s.state] <= 1).map(s => s.key + s.since).join(",")
    property string heard: ""
    onAlarmKeyChanged: {
        const fresh = alarmKey.split(",").filter(k => k !== "" && !heard.split(",").includes(k))
        if (fresh.length > 0 && loaded) {
            if (Modes.chime) chime()
            else if (Modes.holdsAlerts) missed = true     // meeting, game: it rings once when the mode ends
        }
        heard = alarmKey
    }
    function chime() {
        if (Settings.agentsSound && !Notifs.dnd)
            Quickshell.execDetached(["pw-play", "--volume", "0.6", "/usr/share/sounds/freedesktop/stereo/message.oga"])
    }
    property bool missed: false
    Connections {
        target: Modes
        function onLeft(previous, timed) {
            if (root.missed && Modes.chime && root.alarmKey !== "") root.chime()
            if (Modes.chime) root.missed = false
        }
    }
    property bool loaded: false     // no chime for what was already there when the desktop started

    // The one that finished most recently, for a short "done" notice
    readonly property var lastDone: finished.slice().sort((a, b) => b.since - a.since)[0] ?? null

    // Agents on your other machines: one quiet ssh link each, tried again if it drops
    Variants {
        model: Settings.agentsHosts
        Scope {
            id: far
            required property var modelData
            Process {
                id: link
                command: [Theme.riceId, "agent", "watch", far.modelData]
                running: true
                onExited: again.start()
            }
            Timer { id: again; interval: 30000; onTriggered: link.running = true }
        }
    }

    // ---------- usage: tokens, context and time ----------
    // The hub counts when a request ends; `hotcoffee agent usage` hands over the sums.

    // How much of its context window a session has used: 0..1, or -1 when the window is not known
    function contextShare(s) {
        const u = s?.usage
        return u && u.window > 0 ? Math.min(1, u.context / u.window) : -1
    }
    readonly property real fullFrom: 0.85
    readonly property string fullWord: "full"
    function nearlyFull(s) { return !s.helper && !s.virtual && contextShare(s) >= fullFrom }
    function contextWord(s) { return nearlyFull(s) ? fullWord + " · " : "" }

    // 1234 -> "1.2k", 1234567 -> "1.2M"
    function tokens(n) {
        n = n ?? 0
        if (n < 1000) return String(Math.round(n))
        if (n < 999500) return (n < 99950 ? (n / 1000).toFixed(1) : Math.round(n / 1000)) + "k"
        return (n / 1e6).toFixed(n < 99.95e6 ? 1 : 0) + "M"
    }
    function money(d) { return "$" + (d < 10 ? d.toFixed(2) : d < 100 ? d.toFixed(1) : Math.round(d)) }
    // New tokens: what went in fresh and what came out. Text re-read from the cache is counted apart.
    function fresh(u) { return (u?.in ?? 0) + (u?.cache_write ?? 0) + (u?.out ?? 0) }
    // One colour per kind of agent, for charts
    function agentColor(agent) {
        const fixed = { "claude-code": 1, "codex": 2 }
        let i = fixed[agent]
        if (i === undefined) { i = 3; for (const ch of agent) i = (i * 31 + ch.charCodeAt(0)) % hues.length }
        return identity({ hue: i })
    }

    property var usage: ({ days: [], sessions: [], prices_as_of: "" })
    property int usageViewers: 0
    function loadUsage() { usageReader.running = true }
    Process {
        id: usageReader
        command: [Theme.riceId, "agent", "usage"]
        stdout: StdioCollector { onStreamFinished: { try { root.usage = JSON.parse(text) } catch (e) {} } }
    }
    // While the panel is on screen it follows the agents, a little behind them
    Timer { id: usageSoon; interval: 1500; onTriggered: root.loadUsage() }
    onSessionsChanged: if (usageViewers > 0) usageSoon.start()
    property string usageRange: "today"       // today | week | fortnight: what the splits add up

    // ---------- history ----------
    // Every finished request, newest first:
    // [{t, agent, project, prompt, took, steps, outcome, result, hue, session, cwd, model, tokens, events}]
    property var historyAll: []
    readonly property real midnight: { const d = new Date(now * 1000); d.setHours(0, 0, 0, 0); return d.getTime() / 1000 }
    readonly property var history: historyAll.filter(h => h.t >= midnight)       // today's
    property string historyRange: "today"     // today | yesterday | week | all
    property string historyQuery: ""
    property real historyOpen: 0              // the row that is unfolded, by its time
    readonly property var historyShown: {
        const from = historyRange === "today" ? midnight : historyRange === "yesterday" ? midnight - 86400
                   : historyRange === "week" ? midnight - 6 * 86400 : 0
        const to = historyRange === "yesterday" ? midnight : Infinity
        const words = historyQuery.toLowerCase().split(/\s+/).filter(w => w !== "")
        return historyAll.filter(h => {
            if (h.t < from || h.t >= to) return false
            const hay = ((h.prompt ?? "") + " " + (h.project ?? "") + " " + h.agent + " " + label(h.agent) + " " + (h.result ?? "")).toLowerCase()
            return words.every(w => hay.includes(w))
        })
    }
    function loadHistory() { historyReader.running = true }
    Process {
        id: historyReader
        command: [Theme.riceId, "agent", "history", "all"]
        stdout: StdioCollector { onStreamFinished: { try { root.historyAll = JSON.parse(text).reverse() } catch (e) {} } }
    }
    // Pick a finished conversation up again, in a terminal in its folder
    function canResume(h) { return !!h.session && !!h.cwd && installed.some(a => a.id === h.agent) && !h.session.includes("/") }
    function resumeCommand(h) { return [Theme.riceId, "agent", "start", "--agent", h.agent, "--project", h.cwd, "--resume", h.session] }
    function resume(h) { if (canResume(h)) Quickshell.execDetached(resumeCommand(h)) }

    IpcHandler {
        target: "history"
        // For scripts and tests: search and unfold without a keyboard
        function search(text: string): void { root.historyQuery = text }
        function range(name: string): void { root.historyRange = name }
        function expand(index: int): void { root.historyOpen = root.historyShown[index]?.t ?? 0 }
        function count(): int { return root.historyShown.length }
        function resumeCommand(index: int): string {
            const h = root.historyShown[index]
            return h && root.canResume(h) ? root.resumeCommand(h).join(" ") : ""
        }
        function resume(index: int): void { if (root.historyShown[index]) root.resume(root.historyShown[index]) }
        function reload(): void { root.loadHistory(); root.loadUsage() }
        function usageRange(name: string): void { root.usageRange = name }
    }

    // ---------- starting an agent ----------
    property var launchers: []                // [{id, label, installed}]: agents that can be started
    readonly property var installed: launchers.filter(a => a.installed)
    property var prompts: []                  // your saved prompts: [{name, text, scope, placeholders}]
    signal launchRequested(string agent, string project, string prompt)
    function newAgent(agent, project, prompt) { launchRequested(agent ?? "", project ?? "", prompt ?? "") }
    function loadLaunchers() { launcherList.running = true; promptList.running = true; Projects.refresh() }
    Process {
        id: launcherList
        running: true
        command: [Theme.riceId, "agent", "start", "--list"]
        stdout: StdioCollector { onStreamFinished: { try { root.launchers = JSON.parse(text).agents } catch (e) {} } }
    }
    Process {
        id: promptList
        command: [Theme.riceId, "agent", "prompts", "list", "--json"]
        stdout: StdioCollector { onStreamFinished: { try { root.prompts = JSON.parse(text) } catch (e) {} } }
    }
    function start(agent, project) { Quickshell.execDetached([Theme.riceId, "agent", "start", "--agent", agent, "--project", project]) }
    // Rows for the launcher's "c " mode
    property real launchAsked: 0
    function launchRows(q) {
        if (Date.now() - launchAsked > 15000) { launchAsked = Date.now(); Qt.callLater(loadLaunchers) }
        q = q.toLowerCase()
        const rows = []
        if (installed.length === 0) return rows
        if (q === "" || "new agent".includes(q))
            rows.push({ title: "New agent…", sub: "Pick the agent, the project and a first prompt", glyph: "\uf067", tint: Theme.accent,
                        act: () => root.newAgent() })
        for (const p of Projects.list)
            for (const a of installed) {
                const title = a.label + " in " + p.name
                if (q !== "" && !title.toLowerCase().includes(q)) continue
                rows.push({ title: title, sub: p.short + (p.branch ? "  ·  " + p.branch : ""), glyph: "\uf135", tint: agentColor(a.id),
                            note: "start", act: () => root.start(a.id, p.path) })
            }
        for (const p of prompts) {
            if (q !== "" && !("prompt " + p.name + " " + p.text).toLowerCase().includes(q)) continue
            rows.push({ title: p.name, sub: p.text, glyph: "\uf075", tint: Theme.done, note: "saved prompt",
                        act: () => root.newAgent("", "", p.name) })
        }
        return rows.slice(0, 40)
    }
    function took(seconds) {
        if (seconds < 60) return seconds + "s"
        if (seconds < 3600) return Math.floor(seconds / 60) + "m"
        return Math.floor(seconds / 3600) + "h " + Math.floor((seconds % 3600) / 60) + "m"
    }

    function focusWindow(key) { Quickshell.execDetached([Theme.riceId, "agent", "focus", key]) }

    readonly property var order: ({ needs: 0, error: 1, lost: 1, working: 2, done: 3, idle: 4 })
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
        Qt.callLater(() => root.loaded = true)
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
