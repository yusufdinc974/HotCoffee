pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services

// What the Toolkit panel shows and does. All reading and writing is done by
// `hotcoffee toolkit ...`; this only asks it, and keeps a change waiting as a
// plan (a diff) until you press Apply.
Singleton {
    id: root

    property var projects: []          // [{name, path, short, agent}]
    property string project: ""        // a path, or "" for everywhere
    readonly property var projectInfo: projects.find(p => p.path === project) ?? null
    readonly property string projectName: project === "" ? "" : (projectInfo ? projectInfo.name : project.split("/").pop())

    property var listing: ({ items: [], counts: {}, agents: {} })
    property var presets: []
    property bool loaded: false

    property string tab: "items"       // items | presets
    property string filter: "all"      // all | mcp | skill | plugin | hook | agent | doc
    property string selected: ""       // an item id
    property string presetOpen: ""     // a preset id being previewed
    readonly property var items: listing.items ?? []
    readonly property var shown: filter === "all" ? items : items.filter(i => i.kind === filter)
    readonly property var selectedItem: items.find(i => i.id === selected) ?? null
    readonly property var openPreset: presets.find(p => p.id === presetOpen) ?? null

    property var plan: null            // the change waiting for Apply
    property var pending: []           // the command that makes it
    property string message: ""        // a line of news or an error
    property bool trouble: false

    readonly property var kinds: [
        { id: "mcp",    one: "MCP server",  many: "MCP servers",  icon: "" },
        { id: "skill",  one: "Skill",       many: "Skills",       icon: "" },
        { id: "plugin", one: "Plugin",      many: "Plugins",      icon: "" },
        { id: "hook",   one: "Hook",        many: "Hooks",        icon: "" },
        { id: "agent",  one: "Subagent",    many: "Subagents",    icon: "" },
        { id: "doc",    one: "Instructions", many: "Instructions", icon: "" },
    ]
    function kind(id) { return kinds.find(k => k.id === id) ?? kinds[0] }
    // One steady colour per kind, made from the theme so every theme keeps its own look
    function tint(id) {
        switch (id) {
        case "mcp":    return Theme.accent
        case "skill":  return Theme.done
        case "plugin": return Theme.working
        case "hook":   return Theme.needs
        case "agent":  return Theme.mix(Theme.accent, Theme.needs, 0.5)
        default:       return Theme.mix(Theme.muted, Theme.text, 0.35)
        }
    }

    // Each call is its own short-lived process, so two can run side by side
    Component {
        id: runner
        Process {
            id: proc
            property var done
            running: true
            stdout: StdioCollector {
                onStreamFinished: {
                    let answer = null
                    try { answer = JSON.parse(text) } catch (e) {}
                    proc.done(answer)
                    proc.destroy()
                }
            }
        }
    }
    function call(args, done) {
        runner.createObject(root, { command: [Theme.riceId, "toolkit"].concat(args, ["--json"]), done: done })
    }
    function where() { return project === "" ? [] : ["--project", project] }

    function load() {
        call(["projects"], answer => { if (Array.isArray(answer)) root.projects = answer })
        refresh()
    }
    function refresh() {
        call(["list"].concat(where()), answer => {
            if (answer && answer.items) { root.listing = answer; root.loaded = true }
        })
        call(["preset", "list"].concat(where()), answer => { if (Array.isArray(answer)) root.presets = answer })
    }
    function pick(path) {
        if (path === project) return
        project = path
        selected = ""
        say("")
        refresh()
    }
    function say(text, bad) { message = text; trouble = bad === true; if (text !== "") quiet.restart() }
    Timer { id: quiet; interval: 7000; onTriggered: root.message = "" }

    // Ask what a change would do. Nothing is written yet.
    function propose(args) {
        pending = args.concat(where())
        call(pending.concat(["--dry-run"]), answer => {
            if (!answer) return root.say("The toolkit command did not answer.", true)
            if (answer.error) return root.say(answer.error, true)
            if (answer.empty) return root.say(answer.notes && answer.notes.length ? answer.notes[0] : "Nothing to change: it is already like that.")
            root.plan = answer
        })
    }
    function apply() {
        if (!plan) return
        const label = plan.label
        call(pending, answer => {
            root.plan = null
            if (!answer || answer.error) root.say(answer ? answer.error : "The change could not be written.", true)
            else root.say("Done: " + label.charAt(0).toLowerCase() + label.slice(1) + ". Undo takes it back.")
            root.refresh()
        })
    }
    function cancel() { plan = null }

    function toggle(id, agent, on) { propose(["set", id, "--agent", agent, on ? "--on" : "--off"]) }
    function link(id) { propose(["link", id]) }
    function applyPreset(id) {
        if (project === "") return say("Pick a project first: a preset is applied to one project.", true)
        propose(["preset", "apply", id])
    }
    function savePreset(name) {
        if (project === "") return say("Pick a project first.", true)
        if (name.trim() === "") return say("Give the preset a name first.", true)
        propose(["preset", "save", name.trim()])
    }
    function undo() {   // an undo is a change like any other: it is shown first
        pending = ["undo"]
        call(["undo", "--dry-run"], answer => {
            if (!answer) return
            if (answer.error) return root.say(answer.error, true)
            if (answer.empty) return root.say("Nothing to undo.")
            root.plan = answer
        })
    }

    // Everything the panel can do, also from a terminal or a key:
    //   qs -p <repo>/shell ipc call toolkit toggle mcp:project:godot claude off
    IpcHandler {
        target: "toolkit"
        function refresh(): void { root.load() }
        function project(name: string): void {   // a path, a folder name, or "everywhere"
            const found = root.projects.find(p => p.path === name || p.name === name)
            root.pick(name === "everywhere" || name === "" ? "" : (found ? found.path : name))
        }
        function tab(name: string): void { root.tab = name === "presets" ? "presets" : "items"; root.presetOpen = "" }
        function filter(kind: string): void { root.filter = kind }
        function select(id: string): void { root.tab = "items"; root.selected = id }
        function toggle(id: string, agent: string, state: string): void { root.toggle(id, agent, state === "on") }
        function link(id: string): void { root.link(id) }
        function preset(id: string): void { root.tab = "presets"; root.presetOpen = id }
        function presetApply(id: string): void { root.applyPreset(id) }
        function save(name: string): void { root.savePreset(name) }
        function undo(): void { root.undo() }
        function apply(): void { root.apply() }
        function cancel(): void { root.cancel() }
        function state(): string {
            return JSON.stringify({ project: root.project, items: root.items.length, presets: root.presets.length,
                                    plan: root.plan ? root.plan.label : "", message: root.message })
        }
    }
}
