pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick
import qs.services

// What the settings window reads and writes. Every change goes through the
// command line tool into settings.json, so the file stays the one truth and
// can still be edited by hand.
Singleton {
    id: root

    readonly property string cli: Settings.riceId
    property var pending: ({})   // changed in the window, not written yet
    property var sent: ({})      // on their way into the file
    property var queue: []

    property var themes: []          // [{ id, name, mode, bg, surface, ... }]
    property string version: ""
    property string wallpaper: ""    // file name, empty when none is downloaded
    readonly property string theme: get("theme", "mint")

    // Value of a dotted key: a change still on its way wins, then the file.
    function get(key, fallback) {
        if (key in pending) return pending[key]
        if (key in sent) return sent[key]
        let node = Settings.all
        for (const part of key.split(".")) {
            if (node === null || typeof node !== "object" || !(part in node)) return fallback
            node = node[part]
        }
        return node ?? fallback
    }

    // These make Hyprland reload, which is heavy: wait until a drag has settled.
    function heavy(keys) { return keys.some(k => ["look", "keyboard", "apps", "theme", "workspaces", "tests"].includes(k.split(".")[0])) }

    function set(key, value) {
        const next = Object.assign({}, pending)
        next[key] = value
        pending = next
        writer.interval = heavy(Object.keys(next)) ? 400 : 80
        writer.restart()
    }

    // Removes the keys from the file, so the defaults count again.
    function reset(keys) {
        if (!keys.length) return
        const next = Object.assign({}, pending)
        for (const key of keys) delete next[key]
        pending = next
        run([cli, "unset"].concat(keys))
    }

    function run(command) {
        queue.push(command)
        pump()
    }
    // One write at a time: two at once could overwrite each other.
    function pump() {
        if (proc.running || !queue.length) return
        proc.command = queue.shift()
        proc.running = true
    }

    function setTheme(id) { run([cli, "theme", id]) }
    function stepWallpaper(direction) { wallStep.command = [cli, "wallpaper", direction]; wallStep.running = true }
    function refresh() { themeList.running = true; versionProc.running = true; wallNow.running = true }

    Timer {
        id: writer
        onTriggered: {
            const command = [root.cli, "set"]
            for (const key in root.pending) command.push(key, String(root.pending[key]))
            root.sent = Object.assign({}, root.sent, root.pending)
            root.pending = ({})
            root.run(command)
        }
    }
    Process {
        id: proc
        onExited: { settle.restart(); root.pump() }
    }
    // By now the shell has read the file again and no longer needs our copy.
    Timer { id: settle; interval: 300; onTriggered: if (!proc.running && !root.queue.length) root.sent = ({}) }

    Process {
        id: themeList
        command: [root.cli, "theme", "list", "--json"]
        stdout: StdioCollector {
            onStreamFinished: { try { root.themes = JSON.parse(text) } catch (e) {} }
        }
    }
    Process {
        id: versionProc
        command: [root.cli, "version"]
        stdout: StdioCollector { onStreamFinished: root.version = text.trim() }
    }
    Process {
        id: wallNow
        command: [root.cli, "wallpaper", "current"]
        stdout: StdioCollector { onStreamFinished: root.wallpaper = text.trim().split("/").pop() }
    }
    Process {
        id: wallStep
        stdout: StdioCollector { onStreamFinished: root.wallpaper = text.trim().split("/").pop() }
    }
    // Each theme has its own wallpapers.
    onThemeChanged: wallNow.running = true
}
