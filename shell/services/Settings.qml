pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Layout settings from ~/.config/<id>/settings.json, with defaults.
Singleton {
    id: root

    readonly property string riceId: Quickshell.env("RICE_ID") || "hotcoffee"
    readonly property string path:
        (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/" + riceId + "/settings.json"

    property var all: ({})
    readonly property var bar: all.bar ?? ({})

    readonly property int barHeight:  bar.height ?? 34     // thickness of chips and island
    readonly property int barMargin:  bar.margin ?? 8      // gap to the screen edge
    readonly property int barRadius:  bar.radius ?? 17
    readonly property int workspaces: bar.workspaces ?? 9
    readonly property bool clock24h:  bar.clock24h ?? true

    readonly property var agents: all.agents ?? ({})
    readonly property string agentsStyle: agents.style ?? "cafe"      // cafe | studio
    readonly property int agentsWorkspace: agents.workspace ?? 2      // where the Agents deck lives

    readonly property string agentsChildren: agents.children ?? "folded"   // folded | open: threads and helpers

    readonly property var notifications: all.notifications ?? ({})
    readonly property bool notifDnd: notifications.dnd ?? false        // do not disturb
    readonly property int notifTimeout: notifications.timeout ?? 6     // seconds a pop-up stays
    readonly property string osdBacklight: (all.osd ?? ({})).backlight ?? ""   // "" = first one in /sys/class/backlight

    function set(key, value) { Quickshell.execDetached([riceId, "set", key, String(value)]) }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.all = JSON.parse(file.text()) } catch (e) { retry.restart() }
        }
    }
    Timer { id: retry; interval: 120; onTriggered: file.reload() }
}
