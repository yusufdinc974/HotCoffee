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
