pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

// Colours of the current theme. The command line tool writes theme.json;
// this file watches it, so a theme switch recolours everything at once.
Singleton {
    id: root

    readonly property string riceId: Quickshell.env("RICE_ID") || "hotcoffee"
    readonly property string stateDir:
        (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/" + riceId

    property var tokens: ({})
    readonly property bool dark: (tokens.mode ?? "dark") === "dark"
    readonly property string name: tokens.name ?? "Lavender Haze"

    property color bg:      tokens.bg      ?? "#191430"
    property color surface: tokens.surface ?? "#221b40"
    property color text:    tokens.text    ?? "#efe9ff"
    property color muted:   tokens.muted   ?? "#a99cc9"
    property color accent:  tokens.accent  ?? "#a98bff"
    property color working: tokens.working ?? "#a98bff"
    property color needs:   tokens.needs   ?? "#ff7ab0"
    property color done:    tokens.done    ?? "#6fe3b4"

    // Derived colours used by every panel
    readonly property color panel:   Qt.rgba(surface.r, surface.g, surface.b, 0.86)
    readonly property color outline: Qt.rgba(text.r, text.g, text.b, dark ? 0.10 : 0.14)
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    readonly property color faint:   Qt.rgba(text.r, text.g, text.b, 0.08)

    readonly property int fade: 350
    Behavior on bg      { ColorAnimation { duration: root.fade } }
    Behavior on surface { ColorAnimation { duration: root.fade } }
    Behavior on text    { ColorAnimation { duration: root.fade } }
    Behavior on muted   { ColorAnimation { duration: root.fade } }
    Behavior on accent  { ColorAnimation { duration: root.fade } }
    Behavior on working { ColorAnimation { duration: root.fade } }
    Behavior on needs   { ColorAnimation { duration: root.fade } }
    Behavior on done    { ColorAnimation { duration: root.fade } }

    readonly property string uiFont: "Inter"
    readonly property string monoFont: "JetBrainsMono Nerd Font"
    readonly property string iconFont: "JetBrainsMono Nerd Font"

    FileView {
        id: file
        path: root.stateDir + "/theme.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.tokens = JSON.parse(file.text()) } catch (e) { retry.restart() }
        }
    }
    // The file can be caught half-written; read it again a moment later.
    Timer { id: retry; interval: 120; onTriggered: file.reload() }
}
