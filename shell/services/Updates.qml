pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What `hotcoffee updates check` found (updates.json), and the timer that
// runs it every updates.hours hours. A notice says when there is something new.
Singleton {
    id: root

    property var data: ({})
    readonly property var packages: data.packages ?? []
    readonly property var flatpak: data.flatpak ?? []
    readonly property var apps: data.apps ?? []
    readonly property int behind: data.hotcoffee?.behind ?? 0
    readonly property bool reboot: data.reboot ?? false
    readonly property int count: packages.length + flatpak.length + apps.length
    readonly property bool any: count > 0 || behind > 0 || reboot
    property bool checking: false

    readonly property var cfg: Settings.all.updates ?? ({})
    readonly property int hours: cfg.hours ?? 6          // 0: never by itself
    readonly property bool notify: cfg.notify ?? true

    function check() { if (!checking) { checking = true; checker.running = true } }
    function update() { Quickshell.execDetached([Theme.riceId, "updates", "apply"]) }

    FileView {
        id: file
        path: Theme.stateDir + "/updates.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            let d
            try { d = JSON.parse(file.text()) } catch (e) { return }
            const before = (root.data.packages ?? []).length + (root.data.flatpak ?? []).length + (root.data.apps ?? []).length
            const wasChecked = root.data.checked !== undefined
            root.data = d
            if (root.notify && wasChecked && root.count > before)
                Quickshell.execDetached(["notify-send", "-a", "Updates", "-i", "system-software-update",
                    root.count + (root.count === 1 ? " update" : " updates") + " ready", "Click the box in the bar, or Super + U, to see them."])
        }
    }
    Process {
        id: checker
        command: [Theme.riceId, "updates", "check"]
        onExited: root.checking = false
    }
    // First check a few minutes after login, then every `hours`
    Timer {
        running: root.hours > 0
        interval: (Date.now() / 1000 - (root.data.checked ?? 0) > root.hours * 3600) ? 180000 : root.hours * 3600000
        repeat: true
        onTriggered: root.check()
    }
}
