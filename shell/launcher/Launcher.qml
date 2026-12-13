import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.services
import qs.retro
import qs.agents

// The launcher (Super + Space): a search field at the top of the screen.
// Plain text finds apps; a prefix switches to another job:
//   > command   = sum   t theme   a agent   c start an agent
//   e emoji   u symbols   # colours
// A path (/…, ~/…, file://…, quoted or not) opens files and folders, with suggestions.
PanelWindow {
    id: win
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    visible: shown || card.opacity > 0
    WlrLayershell.namespace: Theme.riceId + "-launcher"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    HoldFocus { when: shown }

    property bool shown: false
    property alias query: input.text
    property int sel: 0
    onQueryChanged: { sel = 0; if (mode === "path") pathWait.restart() }

    readonly property string mode: isPath(query) ? "path"
                                 : query.startsWith(">") ? "run"
                                 : query.startsWith("=") ? "calc"
                                 : query.startsWith("t ") ? "theme"
                                 : query.startsWith("a ") ? "agent"
                                 : query.startsWith("c ") ? "start"
                                 : query.startsWith("v ") ? "clip"
                                 : query.startsWith("e ") ? "emoji"
                                 : query.startsWith("u ") ? "symbol"
                                 : query.startsWith("#") ? "colour"
                                 : query.startsWith("s ") ? "shot"
                                 : query.startsWith("w ") ? "web" : "apps"
    // What was typed after the prefix
    readonly property string arg: (mode === "apps" || mode === "path" ? query : query.slice(mode === "run" || mode === "calc" || mode === "colour" ? 1 : 2)).trim()

    readonly property var modes: ({
        apps:  { glyph: "", verb: "Open",   none: "Nothing by that name", hint: "Try fewer letters, or > to run a command" },
        run:   { glyph: "", verb: "Run",    none: "Run a command",        hint: "Type it after the >, then press Enter" },
        calc:  { glyph: "", verb: "Copy",   none: "A little sum",         hint: "Like = 12 * (3 + 4) or = sqrt(2)" },
        theme: { glyph: "", verb: "Switch", none: "No theme by that name", hint: "Type t and a space to see them all" },
        agent: { glyph: "", verb: "Jump",   none: "No agents here",       hint: "Start one in a terminal and it shows up" },
        clip:  { glyph: "\uf0ea", verb: "Copy",   none: clipboard.missing ? "Clipboard history is not installed" : "Nothing copied yet",
                 hint: clipboard.missing ? "sudo pacman -S cliphist, then log in again" : "Copy something and it shows up here.  Shift+Del forgets one" },
        emoji: { glyph: "\uf118", verb: win.pasteVerb, none: "No emoji by that name", hint: "Try a word like heart, cat or party" },
        symbol: { glyph: "\uf1dd", verb: win.pasteVerb, none: "No symbol by that name", hint: "Try arrow, degree, euro, check, box or shrug" },
        colour: { glyph: "\uf1fb", verb: "Copy", none: "Not a colour I can read", hint: "Like #ff8800, f80, rgb(255 136 0) or hsl(32 100% 50%)" },
        shot:  { glyph: "\uf030", verb: "Go",     none: "Nothing by that name", hint: "Screenshots, drawing, copy text, colours, recording" },
        start: { glyph: "\uf135", verb: "Go",     none: "Nothing to start",     hint: "It needs claude or codex installed, and a project folder" },
        path:  { glyph: "\uf07c", verb: "Open",   none: pathInfo.query !== query ? "Looking…" : "Nothing there by that name",
                 hint: "Tab or Right fills in the one picked; Alt+Up goes up a folder.  Spaces, quotes and file:// links are fine" },
        web:   { glyph: "\uf0ac", verb: "Make",   none: "Any site can be an app", hint: "Type its address, like chess.com, or a name then the address" }
    })
    readonly property var chips: [
        { key: ">", label: "command",       mode: "run",   prefix: ">" },
        { key: "=", label: "sum",           mode: "calc",  prefix: "=" },
        { key: "t", label: "themes",        mode: "theme", prefix: "t " },
        { key: "a", label: "agents",        mode: "agent", prefix: "a " },
        { key: "c", label: "new agent", mode: "start", prefix: "c " },
        { key: "v", label: "clipboard",     mode: "clip",  prefix: "v " },
        { key: "e", label: "emoji",         mode: "emoji", prefix: "e " },
        { key: "u", label: "symbols",       mode: "symbol", prefix: "u " },
        { key: "#", label: "colours",       mode: "colour", prefix: "#" },
        { key: "s", label: "capture",       mode: "shot",  prefix: "s " },
        { key: "w", label: "web app",       mode: "web",   prefix: "w " },
        { key: "~/", label: "files",        mode: "path",  prefix: "~/" }
    ]

    function open() {
        // One launcher for all screens: show it where you are looking
        const name = Hyprland.focusedMonitor?.name
        screen = Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0]
        query = ""
        pathInfo = { query: "", info: {} }
        usage.reload()
        themeList.running = true
        shown = true
        input.forceActiveFocus()
    }
    function close() { shown = false }
    function move(by) {
        if (results.length > 0) sel = (sel + by + results.length) % results.length
    }
    function activate(index) {
        // a path typed faster than its suggestions came: open what was typed
        if (mode === "path" && pathInfo.query !== query) { pathDo("open", arg); close(); return }
        const item = results[index ?? sel]
        if (!item) return
        item.act()
        if (!item.stay) close()
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { win.shown ? win.close() : win.open() }
        function open(): void   { win.open() }
        function close(): void  { win.close() }
        function clip(): void   { win.open(); win.query = "v " }   // straight to the clipboard history
        function emoji(): void  { win.open(); win.query = "e " }
        function symbols(): void { win.open(); win.query = "u " }
        function colours(): void { win.open(); win.query = "#" }
        function capture(): void { win.open(); win.query = "s " }
        // For scripts and tests: type, move and press Enter without a keyboard
        function setQuery(text: string): void { win.query = text }
        function move(by: int): void { win.move(by) }
        function activate(): void { win.activate() }
        function getQuery(): string { return win.query }
        function current(): string { return win.results[win.sel]?.title ?? "" }
    }

    // ---------- how often each app was launched ----------
    property var counts: ({})
    FileView {
        id: usage
        path: Theme.stateDir + "/launcher.json"
        printErrors: false      // no file yet on the first run
        onLoaded: { try { win.counts = JSON.parse(usage.text()) } catch (e) { win.counts = {} } }
        onLoadFailed: win.counts = {}
    }
    function bump(id) {
        const next = Object.assign({}, counts)
        next[id] = (next[id] ?? 0) + 1
        counts = next
        usage.setText(JSON.stringify(next, null, 1) + "\n")
    }

    // ---------- themes, asked from the command line tool ----------
    property var themes: []
    Process {
        id: themeList
        running: true           // once at start, then again at every opening
        command: [Theme.riceId, "theme", "json"]
        stdout: StdioCollector {
            onStreamFinished: { try { win.themes = JSON.parse(text) } catch (e) { } }
        }
    }

    // ---------- results: [{title, sub, icon | glyph | swatch, tint, note, act}] ----------
    readonly property var results: {
        if (mode === "run")   return runResults()
        if (mode === "calc")  return calcResults()
        if (mode === "theme") return themeResults()
        if (mode === "agent") return agentResults()
        if (mode === "start") return Agents.launchRows(arg)
        if (mode === "clip")  return clipResults()
        if (mode === "emoji") return pickResults(emojis, "emoji", recent.emoji ?? [])
        if (mode === "symbol") return pickResults(symbols, "symbol", recent.symbol ?? [])
        if (mode === "colour") return colourResults()
        if (mode === "shot")  return shotResults()
        if (mode === "web")   return webResults(arg)
        if (mode === "path")  return pathResults()
        return appResults()
    }

    // The list can shrink on its own (an agent leaves): keep the selection on a row
    onResultsChanged: if (sel >= results.length) sel = 0

    // Name matches first: starts with it, a word starts with it, contains it;
    // then the description; then the letters in order (frfx finds Firefox).
    function score(entry, q) {
        const name = entry.name.toLowerCase()
        if (name.startsWith(q)) return 100
        if (name.split(/[\s\-_.]+/).some(w => w.startsWith(q))) return 80
        if (name.includes(q)) return 60
        const rest = (entry.genericName + " " + entry.comment + " " + entry.keywords + " " + entry.id).toLowerCase()
        if (rest.includes(q)) return 40
        let at = 0
        for (const ch of name) if (ch === q[at]) at++
        return at === q.length ? 20 : 0
    }
    // HotCoffee's own windows, found by name like any app. Each opens the way its key does.
    readonly property var builtins: [
        ["settings",  "Settings",            "Theme, bar, windows, system, keyboard", "preferences config options", "preferences-system", ["settings"]],
        ["party",     "Party",               "Your agents",                     "agents claude codex",        "system-users",       ["agent", "board"]],
        ["quests",    "Quest log",           "Quests and progress",             "game xp issues",             "view-list-text",     ["quest", "toggle"]],
        ["calendar",  "Calendar",            "Days and events",                 "date month",                 "x-office-calendar",  ["cal", "toggle"]],
        ["notify",    "Notification centre", "Notifications you missed",        "messages",                   "preferences-system-notifications", ["notify", "toggle"]],
        ["quick",     "Quick settings",      "Wi-Fi, Bluetooth, sound, night light", "wifi bluetooth volume", "preferences-system-network", ["quick", "toggle"]],
        ["media",     "Media",               "What is playing",                 "music player",               "multimedia-player",  ["media", "playing"]],
        ["games",     "Games shelf",         "Your games",                      "steam play",                 "applications-games", ["media", "games"]],
        ["projects",  "Projects",            "Your project folders",            "code repos",                 "folder",             ["show", "projects"]],
        ["school",    "School",              "Courses and homework",            "study",                      "accessories-dictionary", ["show", "school"]],
        ["read",      "Read",                "Things to read",                  "books articles",             "accessories-text-editor", ["show", "read"]],
        ["note",      "Quick note",          "Write something down",            "notes",                      "accessories-text-editor", ["show", "note"]],
        ["keys",      "Key sheet",           "Every keyboard shortcut",         "shortcuts keybinds help",    "input-keyboard",     ["keys", "toggle"]],
        ["themes",    "Choose a theme",      "Colours and pattern",             "theme colours look",         "preferences-desktop-theme", ["theme", "pick"]],
        ["walls",     "Choose a wallpaper",  "Pictures for the theme",          "background picture",         "preferences-desktop-wallpaper", ["wallpaper", "pick"]],
        ["power",     "Power menu",          "Lock, log out, restart, shut down", "shutdown reboot logout",  "system-shutdown",    ["power", "toggle"]],
        ["webapp",    "Add a web app",       "Any site in its own window, like an app", "website site pwa webapp chess", "web-browser", null, "w "]
    ].map(b => ({ id: "hotcoffee:" + b[0], name: b[1], genericName: "", comment: b[2], keywords: b[3], icon: b[4], args: b[5], prefix: b[6] }))

    function appResults() {
        const q = arg.toLowerCase()
        const used = id => counts[id] ?? 0
        const rows = []
        for (const entry of builtins) {
            const s = q === "" ? 0 : score(entry, q)   // only when asked for by name
            if (s > 0) rows.push({ entry: entry, rank: s + 1 + Math.min(used(entry.id), 15) })
        }
        for (const entry of DesktopEntries.applications.values) {
            if (entry.noDisplay) continue
            const s = q === "" ? 1 : score(entry, q)
            // A much-used app wins among equals, but never beats a better match
            if (s > 0) rows.push({ entry: entry, rank: s + Math.min(used(entry.id), 15) })
        }
        rows.sort((a, b) => q === ""
            ? (used(b.entry.id) - used(a.entry.id)) || a.entry.name.localeCompare(b.entry.name)
            : (b.rank - a.rank) || a.entry.name.localeCompare(b.entry.name))
        const site = webSite(arg)   // an address typed straight in: offer to make it an app
        return (site ? webResults(arg) : []).concat(rows.slice(0, 40).map(r => ({
            title: r.entry.name,
            sub: r.entry.comment || r.entry.genericName || "Application",
            icon: Quickshell.iconPath(r.entry.icon, true),
            tint: Theme.accent,
            stay: !!r.entry.prefix,   // "Add a web app" turns the launcher to w, it does not close it
            act: () => { win.bump(r.entry.id); win.launch(r.entry) }
        })))
    }
    // A site as an app: "chess.com", "https://lichess.org" or "My Chess https://chess.com"
    function webSite(text) {
        const words = text.trim().split(/\s+/)
        const last = words[words.length - 1] || ""
        if (!/^(https?:\/\/)?[\w-]+(\.[\w-]+)+(:\d+)?(\/\S*)?$/.test(last)) return null
        const url = /^https?:\/\//.test(last) ? last : "https://" + last
        const host = url.replace(/^https?:\/\//, "").split(/[\/:]/)[0].replace(/^www\./, "")
        const named = words.slice(0, -1).join(" ")
        return { url: url, name: named || host.charAt(0).toUpperCase() + host.slice(1) }
    }
    function webResults(text) {
        const site = webSite(text)
        if (!site) return []
        return [{ title: "Make " + site.name + " an app", sub: site.url + "  ·  its own window, no browser bars; then in this launcher",
                  glyph: modes.web.glyph, tint: Theme.accent,
                  act: () => Quickshell.execDetached([Theme.riceId, "webapp", "add", site.name, site.url, "--open"]) }]
    }
    function launch(entry) {
        if (entry.prefix) { win.query = entry.prefix; return }
        if (entry.args) Quickshell.execDetached([Theme.riceId].concat(entry.args))
        // GNOME's own Settings only opens when it believes it runs in GNOME
        else if (entry.id.startsWith("org.gnome.Settings") || entry.id.startsWith("gnome-control-center"))
            Quickshell.execDetached(["env", "XDG_CURRENT_DESKTOP=GNOME", "gnome-control-center"])
        else entry.execute()
    }
    function runResults() {
        const cmd = arg
        if (cmd === "") return []
        return [{ title: cmd, sub: "Run this in a shell", glyph: modes.run.glyph, tint: Theme.working, mono: true,
                  act: () => Quickshell.execDetached(["sh", "-c", cmd]) }]
    }
    function calcResults() {
        const value = calc(arg)
        if (value === null) return []
        const answer = String(Number(value.toPrecision(12)))
        return [{ title: answer, sub: arg + "  =  " + answer + "    Enter copies the answer", glyph: "=", tint: Theme.done, big: true,
                  act: () => Quickshell.execDetached(["wl-copy", answer]) }]
    }
    function themeResults() {
        const q = arg.toLowerCase()
        return themes.filter(t => q === "" || t.id.includes(q) || t.name.toLowerCase().includes(q)).map(t => ({
            title: t.name, sub: t.description ?? "", swatch: [t.bg, t.accent, t.needs, t.done],
            note: t.current ? "current" : "", tint: Theme.accent,
            act: () => Quickshell.execDetached([Theme.riceId, "theme", t.id])
        }))
    }
    function agentResults() {
        const q = arg.toLowerCase()
        const rows = []
        for (const s of Agents.sessions) {
            const title = Agents.label(s.agent) + " · " + (s.project || "no project")
            if (q !== "" && !title.toLowerCase().includes(q)) continue
            rows.push({
                title: title, sub: s.detail || s.prompt || "Waiting for a request",
                glyph: Agents.icons[s.state] ?? "", tint: Agents.identity(s),
                note: Agents.stateText(s.state), noteColor: Agents.colorOf(s.state),
                act: () => Agents.focusWindow(s.key)
            })
        }
        return rows
    }

    // ---------- emoji: names from the command line tool, loaded once ----------
    property var emojis: []
    Process {
        id: emojiList
        command: [Theme.riceId, "emoji"]
        stdout: StdioCollector { onStreamFinished: { try { win.emojis = JSON.parse(text) } catch (e) { } } }
    }
    // ---------- symbols, and what you picked last (`hotcoffee pick`) ----------
    property var symbols: []
    Process {
        id: symbolList
        command: [Theme.riceId, "pick", "symbols"]
        stdout: StdioCollector { onStreamFinished: { try { win.symbols = JSON.parse(text) } catch (e) { } } }
    }
    property var recent: ({})
    Process {
        id: recentList
        command: [Theme.riceId, "pick", "recent"]
        stdout: StdioCollector { onStreamFinished: { try { win.recent = JSON.parse(text) } catch (e) { } } }
    }
    readonly property var picker: Settings.all.picker ?? ({})
    readonly property bool typesIn: picker.paste === "type"
    readonly property string pasteVerb: typesIn ? "Type" : "Copy"
    // the change shows at once; the file follows
    function pick(words, after) {
        Quickshell.execDetached([Theme.riceId, "pick"].concat(words))
        if (after) recent = after(Object.assign({}, recent))
    }
    function front(list, value) { return [value].concat((list ?? []).filter(v => v !== value)) }

    // emoji and symbols: the ones you used last first (with nothing typed), then all that match
    function pickResults(all, kind, last) {
        const words = arg.toLowerCase().split(/\s+/).filter(w => w !== "")
        const rows = []
        const named = {}
        if (words.length === 0) {
            for (const e of all) named[e.c] = e
            for (const c of last) if (named[c]) rows.push(Object.assign({ last: true }, named[c]))
        }
        for (const e of all) {
            if (rows.length >= 60) break
            if (words.every(w => e.n.includes(w)) && !(words.length === 0 && last.includes(e.c))) rows.push(e)
        }
        const how = typesIn ? "Enter types it in" : "Enter copies it"
        return rows.map(e => ({
            title: e.c.length > 2 ? e.c : e.n.charAt(0).toUpperCase() + e.n.slice(1),
            sub: (e.c.length > 2 ? e.n : how) + (e.last ? "  ·  used lately, Shift+Del forgets" : ""),
            glyph: e.c.length > 2 ? "☺" : e.c, tint: Theme.paper, big: e.c.length > 2, plainGlyph: true,
            note: e.last ? "recent" : "",
            act: () => win.pick(["use", kind, e.c], r => { r[kind] = win.front(r[kind], e.c); return r }),
            forget: e.last ? () => win.pick(["forget", kind, e.c], r => { r[kind] = (r[kind] ?? []).filter(v => v !== e.c); return r }) : null
        }))
    }

    // ---------- colours: read one, convert it, keep a palette ----------
    function readColour(text) {
        const t = text.trim().toLowerCase()
        let m = /^#?([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/.exec(t)
        if (m) {
            let h = m[1]
            if (h.length === 3) h = h.split("").map(c => c + c).join("")
            return { r: parseInt(h.slice(0, 2), 16), g: parseInt(h.slice(2, 4), 16), b: parseInt(h.slice(4, 6), 16) }
        }
        m = /^(?:rgba?\()?\s*(\d{1,3})[\s,]+(\d{1,3})[\s,]+(\d{1,3})(?:[\s,/]+[\d.]+%?)?\s*\)?$/.exec(t)
        if (m) {
            const v = [m[1], m[2], m[3]].map(Number)
            return v.every(n => n <= 255) ? { r: v[0], g: v[1], b: v[2] } : null
        }
        m = /^hsla?\(\s*(\d{1,3}(?:\.\d+)?)(?:deg)?[\s,]+(\d{1,3}(?:\.\d+)?)%?[\s,]+(\d{1,3}(?:\.\d+)?)%?(?:[\s,/]+[\d.]+%?)?\s*\)$/.exec(t)
        if (m) {
            const c = Qt.hsla((Number(m[1]) % 360) / 360, Math.min(100, m[2]) / 100, Math.min(100, m[3]) / 100, 1)
            return { r: Math.round(c.r * 255), g: Math.round(c.g * 255), b: Math.round(c.b * 255) }
        }
        return null
    }
    function hexOf(c) { return "#" + [c.r, c.g, c.b].map(n => n.toString(16).padStart(2, "0")).join("") }
    function formats(c) {
        const q = Qt.rgba(c.r / 255, c.g / 255, c.b / 255, 1)
        const h = Math.max(0, Math.round(q.hslHue * 360)), s = Math.round(q.hslSaturation * 100), l = Math.round(q.hslLightness * 100)
        return { hex: hexOf(c), rgb: "rgb(" + c.r + ", " + c.g + ", " + c.b + ")", hsl: "hsl(" + h + ", " + s + "%, " + l + "%)" }
    }
    readonly property string colourFormat: ["hex", "rgb", "hsl"].includes(picker.colour_format) ? picker.colour_format : "hex"
    function colourResults() {
        const c = readColour(arg)
        if (arg !== "" && !c) return []
        if (c) {
            const f = formats(c)
            const rows = ["hex", "rgb", "hsl"].map(k => ({
                title: f[k], sub: "Copy as " + k, mono: true, swatch: [f.hex],
                act: () => win.pick(["use", "colour", f[k], "--hex", f.hex], r => win.keep(r, f.hex, false))
            }))
            rows.push({ title: "Keep " + f.hex + " in the palette", sub: "Pinned: it stays at the top", glyph: "\uf08d", tint: Theme.accent,
                        stay: true, act: () => { win.pick(["keep", f.hex, "--pin"], r => win.keep(r, f.hex, true)); win.query = "#" } })
            return rows
        }
        const rows = [{ title: "Pick a colour from the screen", sub: "Click anywhere; it is copied and kept here", glyph: "\uf1fb", tint: Theme.done,
                        act: () => Quickshell.execDetached([Theme.riceId, "pick", "colour"]) }]
        for (const p of recent.colours ?? []) {
            const f = formats(readColour(p.hex))
            rows.push({
                title: f[win.colourFormat], sub: (win.colourFormat === "hex" ? f.rgb : f.hex) + (p.pinned ? "  ·  pinned, Ctrl+P unpins" : "  ·  Ctrl+P pins, Shift+Del forgets"),
                mono: true, swatch: [p.hex], note: p.pinned ? "pinned" : "",
                act: () => win.pick(["use", "colour", f[win.colourFormat], "--hex", p.hex], r => win.keep(r, p.hex, false)),
                pin: () => win.pick(p.pinned ? ["unpin", p.hex] : ["keep", p.hex, "--pin"], r => {
                    r.colours = (r.colours ?? []).map(x => x.hex === p.hex ? { hex: x.hex, pinned: !p.pinned } : x); return r }),
                forget: () => win.pick(["forget", "colour", p.hex], r => { r.colours = (r.colours ?? []).filter(x => x.hex !== p.hex); return r })
            })
        }
        const theme = [["Accent", Theme.accent], ["Working", Theme.working], ["Needs you", Theme.needs], ["Done", Theme.done],
                       ["Background", Theme.bg], ["Paper", Theme.paper], ["Ink", Theme.ink], ["Text", Theme.text], ["Muted", Theme.muted]]
        for (const [name, col] of theme) {
            const f = formats({ r: Math.round(col.r * 255), g: Math.round(col.g * 255), b: Math.round(col.b * 255) })
            rows.push({ title: f[win.colourFormat], sub: "Theme: " + name, mono: true, swatch: [f.hex], note: "theme",
                        act: () => win.pick(["use", "colour", f[win.colourFormat], "--hex", f.hex], r => win.keep(r, f.hex, false)) })
        }
        return rows
    }
    function keep(r, hex, pin) {
        const old = (r.colours ?? []).find(x => x.hex === hex)
        r.colours = [{ hex: hex, pinned: pin || !!(old && old.pinned) }].concat((r.colours ?? []).filter(x => x.hex !== hex))
        return r
    }

    // ---------- capture: the screenshot, text, colour and recording tools ----------
    function later(words) {   // after the launcher has gone, so it is not in the picture
        return () => Quickshell.execDetached(["sh", "-c", "sleep 0.35; exec \"$0\" \"$@\"", Theme.riceId].concat(words))
    }
    function shotResults() {
        const q = arg.toLowerCase()
        const rows = Power.recording
            ? [{ title: "Stop recording", sub: "Saves it to Videos/Recordings", glyph: "\uf04d", tint: Theme.needs, act: later(["record", "stop"]) }]
            : []
        rows.push(
            { title: "Screenshot of a region", sub: "Draw a box; saved and copied", glyph: "\uf125", tint: Theme.accent, act: later(["shot", "region"]) },
            { title: "Screenshot of the screen", sub: "The screen you are on", glyph: "\uf108", tint: Theme.accent, act: later(["shot", "screen"]) },
            { title: "Draw on a region", sub: "Arrows, boxes, text and blur; Enter saves and copies", glyph: "\uf1fc", tint: Theme.working, act: later(["shot", "draw"]) },
            { title: "Copy the text in a region", sub: "Reads the words in a picture and copies them", glyph: "\uf031", tint: Theme.working, act: later(["shot", "text"]) },
            { title: "Pick a colour", sub: "Click anywhere; the hex code is copied", glyph: "\uf1fb", tint: Theme.done, act: later(["shot", "color"]) })
        if (!Power.recording) rows.push(
            { title: "Record the screen", sub: "With its sound; Super + Shift + X or the red dot stops it", glyph: "\uf03d", tint: Theme.needs, act: later(["record", "start"]) },
            { title: "Record a region", sub: "Draw a box first", glyph: "\uf03d", tint: Theme.needs, act: later(["record", "start", "--region"]) })
        return rows.filter(r => q === "" || r.title.toLowerCase().includes(q))
    }

    // ---------- files and folders: a path typed or pasted in ----------
    function isPath(text) {
        let t = text.trim()
        if (t.length >= 2 && t[0] === t[t.length - 1] && (t[0] === "'" || t[0] === '"')) t = t.slice(1, -1).trim()
        else if (t[0] === "'" || t[0] === '"') t = t.slice(1)
        return t.startsWith("/") || t === "~" || t.startsWith("~/") || t.startsWith("file://")
            || t === "$HOME" || t.startsWith("$HOME/") || t.startsWith("${HOME}")
    }
    // what `hotcoffee path complete` said about the text in `query`
    property var pathInfo: ({ query: "", info: {} })
    property string pathAsked: ""
    Timer {
        id: pathWait
        interval: 60
        onTriggered: if (!pathList.running) { win.pathAsked = win.query; pathList.running = true }
    }
    Process {
        id: pathList
        command: [Theme.riceId, "path", "complete", win.pathAsked]
        stdout: StdioCollector {
            onStreamFinished: { try { win.pathInfo = { query: win.pathAsked, info: JSON.parse(text) } } catch (e) { } }
        }
        // typed on while it looked: look again
        onExited: if (win.mode === "path" && win.pathAsked !== win.query) pathWait.restart()
    }
    function pathDo(action, path) { Quickshell.execDetached([Theme.riceId, "path", action, path]) }
    function baseName(p) { const parts = p.replace(/\/+$/, "").split("/"); return parts[parts.length - 1] || "/" }
    // Fill the picked suggestion into the field (a folder gets its slash, to look inside)
    function pathFill(row) {
        if (row?.entry) { query = row.entry.shown + (row.entry.dir ? "/" : ""); return true }
        const info = pathInfo.info
        const entries = (info.entries ?? [])
        if (entries.length === 0) return false
        if (entries.length === 1) { pathFill({ entry: entries[0] }); return true }
        // several: as far as they all agree, then pick the first one
        const names = entries.map(e => e.name)
        let common = names.reduce((a, b) => { let i = 0; while (i < a.length && i < b.length && a[i] === b[i]) i++; return a.slice(0, i) })
        if (common.length > (info.base ?? "").length) {
            const shown = entries[0].shown
            query = shown.slice(0, shown.length - entries[0].name.length) + common
            return true
        }
        const first = results.findIndex(r => r.entry)
        if (first >= 0) sel = first
        return true
    }
    function pathUp() {
        const t = arg.replace(/^['"]|['"]$/g, "").replace(/\/+$/, "")
        const cut = t.lastIndexOf("/")
        if (t === "~" || t === "" ) return
        query = cut <= 0 ? "/" : t.slice(0, cut + 1)
    }
    function pathResults() {
        const info = pathInfo.info
        if (pathInfo.query !== query && pathInfo.query === "") return []
        const rows = []
        const name = info.path ? baseName(info.path) : ""
        if (info.kind === "dir") rows.push(
            { title: "Open " + name, sub: "In the file manager  ·  " + info.shown, glyph: "\uf07c", tint: Theme.accent, verb: "Open",
              act: () => win.pathDo("open", info.path) },
            { title: "A terminal in " + name, sub: info.shown, glyph: "\uf120", tint: Theme.working, verb: "Go",
              act: () => win.pathDo("here", info.path) },
            { title: "Copy the path", sub: info.path, glyph: "\uf0c5", tint: Theme.done, mono: true, verb: "Copy",
              act: () => win.pathDo("copy", info.path) })
        else if (info.kind === "file") {
            rows.push({ title: "Open " + name, sub: "With its usual app  ·  " + info.shown, glyph: "\uf15b", tint: Theme.accent, verb: "Open",
                        act: () => win.pathDo("open", info.path) })
            if (info.exec) rows.push({ title: "Run " + name, sub: "In a terminal that stays open", glyph: "\uf120", tint: Theme.needs, verb: "Run",
                                       act: () => win.pathDo("run", info.path) })
            rows.push(
                { title: "Show it in its folder", sub: "The file manager, with it picked", glyph: "\uf07c", tint: Theme.working, verb: "Show",
                  act: () => win.pathDo("reveal", info.path) },
                { title: "Copy the path", sub: info.path, glyph: "\uf0c5", tint: Theme.done, mono: true, verb: "Copy",
                  act: () => win.pathDo("copy", info.path) })
        }
        for (const e of info.entries ?? []) rows.push({
            title: e.name + (e.dir ? "/" : ""), sub: e.dir ? "Folder  ·  Tab or Enter looks inside" : (e.exec ? "A program" : "File") + "  ·  Tab fills it in",
            glyph: e.dir ? "\uf07b" : e.exec ? "\uf120" : "\uf15b", tint: e.dir ? Theme.accent : Theme.paper,
            mono: true, entry: e, stay: e.dir, verb: e.dir ? "Inside" : "Open",
            act: () => e.dir ? win.pathFill({ entry: e }) : win.pathDo("open", e.path)
        })
        if ((info.more ?? 0) > 0) rows.push({ title: info.more + " more", sub: "Type more of the name to see them", glyph: "…", tint: Theme.paper,
                                              stay: true, act: () => {} })
        return rows
    }

    // ---------- clipboard history, from cliphist ----------
    onModeChanged: {
        if (mode === "clip") clipboard.load()
        if (mode === "emoji" && emojis.length === 0) emojiList.running = true
        if (mode === "symbol" && symbols.length === 0) symbolList.running = true
        if (mode === "emoji" || mode === "symbol" || mode === "colour") recentList.running = true
    }
    QtObject {
        id: clipboard
        property var rows: []      // [{id, text}], newest first
        property bool missing: false
        function load() { clipList.running = true }
        function forget(row) {
            Quickshell.execDetached(["sh", "-c", 'printf "%s\\t%s\\n" "$1" "$2" | cliphist delete', "sh", row.id, row.text])
            rows = rows.filter(r => r.id !== row.id)
        }
    }
    Process {
        id: clipList
        command: ["sh", "-c", "command -v cliphist >/dev/null || exit 3; cliphist list | head -n 200"]
        stdout: StdioCollector {
            onStreamFinished: clipboard.rows = text.split("\n").filter(l => /^\d+\t/.test(l)).map(l => {
                const tab = l.indexOf("\t")
                return { id: l.slice(0, tab), text: l.slice(tab + 1) }
            })
        }
        onExited: code => clipboard.missing = code === 3
    }
    function clipResults() {
        const q = arg.toLowerCase()
        return clipboard.rows.filter(r => q === "" || r.text.toLowerCase().includes(q)).slice(0, 60).map(r => {
            const picture = /^\[\[ binary data/.test(r.text)
            const size = picture ? (r.text.match(/(\d+x\d+)/) ?? ["", ""])[1] : ""
            return {
                title: picture ? "A picture" + (size ? "  " + size : "") : r.text.replace(/\s+/g, " ").trim().slice(0, 140),
                sub: picture ? "Copied image" : r.text.length > 140 ? "Text, " + r.text.length + " letters" : "Text",
                glyph: picture ? "\uf03e" : "\uf0ea", tint: Theme.accent, mono: !picture, row: r,
                act: () => Quickshell.execDetached(["sh", "-c", 'printf "%s\\t\\n" "$1" | cliphist decode | wl-copy', "sh", r.id])
            }
        })
    }

    // A small calculator: + - * / % ^, brackets, pi, e and a few functions.
    // Written out by hand so that nothing typed here is ever run as code.
    function calc(text) {
        const src = text.toLowerCase().replace(/\s+/g, "").replace(/×/g, "*").replace(/÷/g, "/").replace(/,/g, ".")
        if (src === "") return null
        const fns = { sqrt: Math.sqrt, sin: Math.sin, cos: Math.cos, tan: Math.tan, ln: Math.log, log: Math.log10,
                      abs: Math.abs, round: Math.round, floor: Math.floor, ceil: Math.ceil }
        const names = { pi: Math.PI, e: Math.E }
        let i = 0
        function sum() {
            let v = product()
            while (src[i] === "+" || src[i] === "-") v = src[i++] === "+" ? v + product() : v - product()
            return v
        }
        function product() {
            let v = sign()
            while (src[i] === "*" || src[i] === "/" || src[i] === "%") {
                const op = src[i++], r = sign()
                v = op === "*" ? v * r : op === "/" ? v / r : v % r
            }
            return v
        }
        function sign() {
            if (src[i] === "-") { i++; return -sign() }
            if (src[i] === "+") { i++; return sign() }
            const base = atom()
            if (src[i] === "^") { i++; return Math.pow(base, sign()) }
            return base
        }
        function atom() {
            if (src[i] === "(") {
                i++
                const v = sum()
                if (src[i++] !== ")") throw "bracket"
                return v
            }
            const num = /^(\d+\.?\d*|\.\d+)(e[+-]?\d+)?/.exec(src.slice(i))
            if (num) { i += num[0].length; return Number(num[0]) }
            const word = /^[a-z]+/.exec(src.slice(i))
            if (!word) throw "what"
            i += word[0].length
            if (src[i] === "(" && fns[word[0]]) return fns[word[0]](atom())
            if (word[0] in names) return names[word[0]]
            throw "name"
        }
        try {
            const v = sum()
            return i === src.length && isFinite(v) ? v : null
        } catch (e) { return null }
    }

    // ---------- the picture ----------
    Rectangle {
        anchors.fill: parent
        color: Theme.alpha(Theme.bg, 0.55)
        opacity: win.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        // only a click outside the card closes (taps on it reach this handler too)
        TapHandler { onTapped: point => { if (!card.contains(card.mapFromItem(parent, point.position.x, point.position.y))) win.close() } }
    }

    Rectangle {   // the card's hard shadow
        x: card.x + Theme.drop; y: card.y + Theme.drop
        width: card.width; height: card.height
        color: Theme.shadow
        opacity: card.opacity
    }
    Rectangle {
        id: card
        readonly property int pad: 14
        anchors.horizontalCenter: parent.horizontalCenter
        y: 120 + (win.shown ? 0 : -14)
        width: 660
        height: body.height + pad * 2 + 22
        color: Theme.paper
        border.width: Theme.line
        border.color: Theme.ink
        opacity: win.shown ? 1 : 0
        scale: win.shown ? 1 : 0.97
        clip: true
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
        Behavior on y { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }

        MouseArea { anchors.fill: parent }      // a click on the card is not a click outside

        // a title bar, like every window
        Rectangle {
            x: Theme.line; y: Theme.line
            width: card.width - Theme.line * 2; height: 22
            color: Theme.titleFill
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Theme.line; color: Theme.ink }
            Row {
                anchors.centerIn: parent
                spacing: 8
                Stripes { width: (card.width - runTitle.implicitWidth) / 2 - 24; anchors.verticalCenter: parent.verticalCenter }
                Text { id: runTitle; text: "Run"; font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold; color: Theme.ink }
                Stripes { width: (card.width - runTitle.implicitWidth) / 2 - 24; anchors.verticalCenter: parent.verticalCenter }
            }
        }

        Column {
            id: body
            x: card.pad; y: card.pad + 22
            width: card.width - card.pad * 2
            spacing: 10

            // Search field
            Rectangle {
                width: parent.width; height: 46
                color: Theme.screen
                border.width: Theme.line
                border.color: Theme.ink

                Text {
                    id: lens
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    text: win.modes[win.mode].glyph
                    font.family: Theme.iconFont; font.pixelSize: 16
                    color: Theme.screenText
                }
                TextInput {
                    id: input
                    anchors { left: lens.right; leftMargin: 14; right: esc.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    focus: true
                    clip: true
                    font.family: Theme.monoFont; font.pixelSize: 16
                    color: Theme.screenText
                    selectionColor: Theme.screenText
                    selectedTextColor: Theme.screen
                    Keys.onPressed: event => {
                        const k = event.key
                        const path = win.mode === "path"
                        if (k === Qt.Key_Escape) win.close()
                        else if (path && k === Qt.Key_Tab) win.pathFill(win.results[win.sel])
                        else if (path && k === Qt.Key_Right && input.cursorPosition === input.length && win.results[win.sel]?.entry)
                            win.pathFill(win.results[win.sel])
                        else if (path && ((k === Qt.Key_Up && (event.modifiers & Qt.AltModifier))
                                          || (k === Qt.Key_Backspace && (event.modifiers & Qt.ControlModifier)))) win.pathUp()
                        else if (k === Qt.Key_Down || k === Qt.Key_Tab) win.move(1)
                        else if (k === Qt.Key_Up || k === Qt.Key_Backtab) win.move(-1)
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter) win.activate()
                        else if (k === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier) && win.mode === "clip" && win.results[win.sel])
                            clipboard.forget(win.results[win.sel].row)
                        else if (k === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier) && win.results[win.sel]?.forget)
                            win.results[win.sel].forget()
                        else if (k === Qt.Key_P && (event.modifiers & Qt.ControlModifier) && win.results[win.sel]?.pin)
                            win.results[win.sel].pin()
                        else return
                        event.accepted = true
                    }
                    Text {
                        visible: input.text === ""
                        text: "Search your apps, or type ~/ for files"
                        font: input.font
                        color: Theme.screenText; opacity: 0.5
                    }
                }
                Keycap { id: esc; text: "esc"; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } }
            }

            // The prefixes, as a reminder; a click types one for you
            Flow {
                x: 4
                width: parent.width - 8
                spacing: 6
                Repeater {
                    model: win.chips
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool on: win.mode === modelData.mode
                        height: 22
                        width: chipRow.implicitWidth + 12
                        color: on ? Theme.ink : (chipHover.hovered ? Theme.fill(4) : Theme.paper)
                        border.width: Theme.line
                        border.color: Theme.ink
                        Behavior on color { ColorAnimation { duration: 150 } }
                        Row {
                            id: chipRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: chip.modelData.key
                                font.family: Theme.monoFont; font.pixelSize: 12; font.weight: Font.Bold
                                color: chip.on ? Theme.paper : Theme.ink
                            }
                            Text {
                                text: chip.modelData.label
                                font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.Medium
                                color: chip.on ? Theme.paper : Theme.ink
                            }
                        }
                        HoverHandler { id: chipHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: { win.query = chip.on ? "" : chip.modelData.prefix; input.forceActiveFocus() } }
                    }
                }
            }

            // Results
            ListView {
                id: list
                width: parent.width
                height: Math.min(contentHeight, 7 * 64 - 4)
                visible: count > 0
                clip: true
                spacing: 4
                model: win.results
                currentIndex: win.sel
                highlightMoveDuration: 120
                boundsBehavior: Flickable.StopAtBounds

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool current: index === win.sel
                    width: list.width; height: 54
                    color: current ? Theme.fill(4) : "transparent"
                    border.width: current ? Theme.line : 0
                    border.color: Theme.ink
                    Behavior on color { ColorAnimation { duration: 120 } }

                    // Icon, glyph or colour swatch
                    Rectangle {
                        id: tile
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        width: 40; height: 40
                        readonly property bool plain: (row.modelData.icon ?? "") !== ""
                        color: row.modelData.swatch ? row.modelData.swatch[0] : plain ? "transparent" : row.modelData.tint
                        border.width: tile.plain ? 0 : Theme.line
                        border.color: Theme.ink
                        Image {
                            anchors.centerIn: parent
                            width: 36; height: 36
                            sourceSize: Qt.size(72, 72)
                            visible: tile.plain
                            source: row.modelData.icon ?? ""
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                        }
                        // No icon: the first letter (apps) or the row's own sign
                        Text {
                            anchors.centerIn: parent
                            visible: !tile.plain && !row.modelData.swatch
                            text: row.modelData.glyph ?? row.modelData.title.charAt(0).toUpperCase()
                            font.family: row.modelData.plainGlyph ? Theme.uiFont : row.modelData.glyph && row.modelData.glyph !== "=" ? Theme.iconFont : Theme.uiFont
                            font.pixelSize: row.modelData.plainGlyph ? 22 : 18
                            font.weight: row.modelData.plainGlyph ? Font.Normal : Font.Bold
                            color: row.modelData.plainGlyph ? Theme.text : Theme.bg
                        }
                        // A theme: its three signal colours on its own background
                        Row {
                            anchors.centerIn: parent
                            spacing: 3
                            visible: !!row.modelData.swatch
                            Repeater {
                                model: row.modelData.swatch ? row.modelData.swatch.slice(1) : []
                                Rectangle { required property var modelData; width: 9; height: 9; color: modelData; border.width: Theme.line; border.color: Theme.ink }
                            }
                        }
                    }
                    Column {
                        anchors { left: tile.right; leftMargin: 14; right: side.left; rightMargin: 12; verticalCenter: parent.verticalCenter }
                        spacing: 2
                        Text {
                            width: parent.width
                            text: row.modelData.title
                            elide: Text.ElideRight
                            font.family: row.modelData.mono ? Theme.monoFont : Theme.uiFont
                            font.pixelSize: row.modelData.big ? 20 : 15
                            font.weight: Font.DemiBold
                            color: Theme.text
                        }
                        Text {
                            width: parent.width
                            text: row.modelData.sub
                            visible: text !== ""
                            elide: Text.ElideRight
                            font.family: Theme.uiFont; font.pixelSize: 12
                            color: row.current ? Theme.mix(Theme.muted, Theme.text, 0.45) : Theme.muted
                        }
                    }
                    Row {
                        id: side
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: text !== ""
                            text: row.modelData.note ?? ""
                            font.family: Theme.uiFont; font.pixelSize: 12; font.weight: Font.DemiBold
                            color: row.modelData.noteColor ?? Theme.accent
                        }
                        Keycap {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: row.current
                            text: (row.modelData.verb ?? win.modes[win.mode].verb) + "  ⏎"
                            strong: true
                        }
                    }
                    // Only a moving pointer picks a row, so the list can change under a resting one
                    HoverHandler { id: rowHover; cursorShape: Qt.PointingHandCursor; onPointChanged: win.sel = row.index }
                    TapHandler { onTapped: win.activate(row.index) }
                }
            }

            // Nothing to show: a sleepy cup and a hint
            Item {
                width: parent.width; height: 132
                visible: list.count === 0
                Item {
                    id: sleepy
                    x: 34; width: 96; height: 96
                    anchors.verticalCenter: parent.verticalCenter
                    Monitor { state_: "idle"; tint: Theme.accent; size: 0.6 }
                }
                Column {
                    anchors { left: sleepy.right; leftMargin: 22; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    Text {
                        text: win.modes[win.mode].none
                        font.family: Theme.uiFont; font.pixelSize: 17; font.weight: Font.DemiBold
                        color: Theme.text
                    }
                    Text {
                        width: parent.width
                        text: win.modes[win.mode].hint
                        wrapMode: Text.WordWrap
                        font.family: Theme.uiFont; font.pixelSize: 13
                        color: Theme.muted
                    }
                }
            }
        }
    }

    // A key drawn as a key
    component Keycap: Rectangle {
        property alias text: cap.text
        property bool strong: false
        width: cap.implicitWidth + 14; height: 22
        color: Theme.paper
        border.width: Theme.line
        border.color: Theme.ink
        Text {
            id: cap
            anchors.centerIn: parent
            font.family: Theme.uiFont; font.pixelSize: 11; font.weight: Font.DemiBold
            color: Theme.ink
        }
    }
}
